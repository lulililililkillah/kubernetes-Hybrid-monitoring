"""Exercise the actual WireGuard and nftables rules inside a disposable Ubuntu VM."""

from pathlib import Path
import os
import subprocess
import sys
import tempfile
import time

from test_network import render


SITES = ("hub", "linux", "windows")
NODES = (*SITES, "client", "invoice")
SOCKET_TEST = """
import socket, sys
with socket.create_connection(('10.20.0.21', int(sys.argv[1])), timeout=2) as connection:
    connection.sendall(b'GET / HTTP/1.0\\r\\n\\r\\n')
    assert connection.recv(20).startswith(b'HTTP/')
"""


def run(*args, input_text=None, check=True):
    return subprocess.run(
        args, input=input_text, text=True, check=check, capture_output=True, timeout=30
    )


def main():
    if os.geteuid() != 0:
        sys.exit("Run as root inside a disposable Ubuntu gateway VM.")

    prefix = f"hl{os.getpid():x}"
    namespaces = {node: f"{prefix}-{node}" for node in NODES}
    created = []
    services = []

    def inside(node, *args, **options):
        return run("ip", "netns", "exec", namespaces[node], *args, **options)

    def veth(index, left, left_name, left_ip, right, right_name, right_ip):
        a, b = f"{prefix}a{index}", f"{prefix}b{index}"
        run("ip", "link", "add", a, "netns", namespaces[left], "type", "veth",
            "peer", "name", b, "netns", namespaces[right])
        for node, temp, name, address in ((left, a, left_name, left_ip),
                                           (right, b, right_name, right_ip)):
            inside(node, "ip", "link", "set", temp, "name", name)
            inside(node, "ip", "address", "add", address, "dev", name)
            inside(node, "ip", "link", "set", name, "up")

    try:
        for node in NODES:
            run("ip", "netns", "add", namespaces[node])
            created.append(node)
            inside(node, "ip", "link", "set", "lo", "up")
        veth(0, "hub", "h0", "192.0.2.1/30", "linux", "labwan0", "192.0.2.2/30")
        veth(1, "hub", "h1", "198.51.100.1/30", "windows", "labwan0", "198.51.100.2/30")
        veth(2, "linux", "lablan0", "10.10.0.1/24", "client", "eth0", "10.10.0.50/24")
        veth(3, "windows", "lablan0", "10.20.0.1/24", "invoice", "eth0", "10.20.0.21/24")
        inside("client", "ip", "route", "add", "default", "via", "10.10.0.1")
        inside("invoice", "ip", "route", "add", "default", "via", "10.20.0.1")
        inside("invoice", "ip", "address", "add", "10.20.0.10/24", "dev", "eth0")

        keys = {site: run("wg", "genkey").stdout.strip() for site in SITES}
        public = {site: run("wg", "pubkey", input_text=key + "\n").stdout.strip()
                  for site, key in keys.items()}
        endpoints = {"hub": "192.0.2.1", "linux": "192.0.2.1", "windows": "198.51.100.1"}
        with tempfile.TemporaryDirectory(prefix="hybrid-lab-net-") as temp:
            for site in SITES:
                directory = Path(temp) / site
                directory.mkdir(mode=0o700)
                config = directory / "wg0.conf"
                config.touch(mode=0o600)
                config.write_text(render("wg0.conf.j2", site, keys[site], public, endpoints[site]))
                firewall = directory / "rules.nft"
                firewall.write_text(render("rules.nft.j2", site, keys[site], public, endpoints[site]))
                inside(site, "nft", "--check", "--file", str(firewall))
                inside(site, "nft", "--file", str(firewall))
                inside(site, "sysctl", "-w", "net.ipv4.ip_forward=1")
                inside(site, "wg-quick", "up", str(config))
                dns = directory / "dnsmasq.conf"
                dns.write_text(render("dnsmasq.conf.j2", site, keys[site], public, endpoints[site]))
                inside(site, "dnsmasq", "--test", f"--conf-file={dns}")
                services.append(subprocess.Popen(
                    ["ip", "netns", "exec", namespaces[site], "dnsmasq",
                     "--keep-in-foreground", f"--conf-file={dns}"],
                    stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                ))

            for port in (443, 445):
                services.append(subprocess.Popen(
                    ["ip", "netns", "exec", namespaces["invoice"], "python3", "-m",
                     "http.server", str(port), "--bind", "10.20.0.21"],
                    stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                    cwd=temp,
                ))
            services.append(subprocess.Popen(
                ["ip", "netns", "exec", namespaces["invoice"], "dnsmasq",
                 "--keep-in-foreground", "--conf-file=/dev/null", "--no-resolv",
                 "--bind-interfaces", "--listen-address=10.20.0.10",
                 "--host-record=dc01.ad.lab.test,10.20.0.10"],
                stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
            ))
            time.sleep(1)
            if any(service.poll() is not None for service in services):
                raise RuntimeError("A disposable DNS or HTTP fixture failed to start.")

            inside("client", "ping", "-4", "-M", "do", "-s", "1352", "-c", "2", "-W", "3",
                   "10.20.0.21")
            print("PASS: Both WireGuard spokes route 1380-byte IPv4 packets across the hub.")
            inside("client", "python3", "-c", SOCKET_TEST, "443")
            inside("invoice", "python3", "-c", SOCKET_TEST, "445")
            blocked = inside("client", "python3", "-c", SOCKET_TEST, "445", check=False)
            if blocked.returncode == 0 or "TimeoutError" not in blocked.stderr:
                raise RuntimeError("TCP 445 did not time out across the hub.")
            print("PASS: Cross-site TCP 443 works and TCP 445 is blocked while its listener is up.")
            for resolver, record, expected in (
                ("10.10.0.1", "invoice.lab.test", "10.20.0.21"),
                ("10.10.0.1", "dc01.ad.lab.test", "10.20.0.10"),
            ):
                actual = inside("client", "dig", "+short", "+time=2", "+tries=1", f"@{resolver}",
                                record).stdout.strip()
                if actual != expected:
                    raise RuntimeError(f"{record} resolved to {actual!r}, expected {expected!r}.")
            print("PASS: The Linux LAN resolver answers lab.test and forwards the AD zone.")
    except subprocess.CalledProcessError as error:
        sys.exit(f"Network validation failed: {error.stderr.strip()}")
    finally:
        for service in reversed(services):
            if service.poll() is None:
                service.terminate()
                service.wait(timeout=5)
        for node in reversed(created):
            run("ip", "netns", "delete", namespaces[node], check=False)


if __name__ == "__main__":
    main()
