# Verify Phase 01

The Linux gateway and Lightsail hub passed private SSH, bidirectional overlay MTU checks, and the Linux-to-hub DNS query. See the [AWS pilot record](../04-clusters/aws-pilot.md) for the live two-peer results. Run the full checks below after the Windows peer is enrolled.

Run the controller from the repository root. On the **physical Linux host**, use the **Linux lead's normal account** after restoring private hub connectivity and updating the SSH inventory. The Windows lead runs the same playbook from the **Ubuntu gateway console** with that gateway's local inventory as described in the [Windows tasks](tasks-B.md).

```bash
ansible-playbook -i lab.local/inventory.yml --limit 'hub,linux-gateway' automation/network/verify.yml
```

Both sites must be online. Expect the addresses `10.200.0.1/24`, `10.200.0.2/24`, and `10.200.0.3/24` across the two runs, IPv4 forwarding equal to `1`, private DNS answers, and successful DF pings of 1352 bytes of ICMP payload to each remote peer.

From a **Linux LAN test guest** as a **regular user**, run:

```bash
ip -4 route get 10.20.0.1
ping -4 -c 3 -W 2 10.20.0.1
dig @10.10.0.1 invoice.lab.test A +short
```

Expect the first hop to be `10.10.0.1`, the ping to succeed, and DNS to return `10.20.0.21`. Check the reverse path from a **Windows LAN test guest**, as its regular Windows user, in **Windows PowerShell**:

```powershell
Test-NetConnection -ComputerName '10.10.0.1' -InformationLevel Detailed
Resolve-DnsName -Name 'shop.lab.test' -Type A -Server '10.20.0.1'
```

Expect `PingSucceeded : True` and the DNS address `10.10.0.30`. A DNS record can be correct before the application begins listening. The AD forwarding check becomes live when DC01 is installed and authoritative in Phase 03.

## Repeatable Linux integration test

On a **disposable Ubuntu 24.04 gateway VM** as its **sudo-capable local administrator**, install the dependencies and run the network namespace test from a copy of the repository. The script builds five isolated network namespaces. It creates real WireGuard interfaces, loads the production firewall templates, then removes the test namespaces on exit.

```bash
sudo apt-get update
sudo apt-get install -y wireguard-tools nftables dnsmasq dnsutils python3-jinja2 python3-yaml
sudo python3 tests/network_namespaces.py
```

Expect 1380-byte IPv4 packets and TCP 443 to pass across the hub, TCP 445 to time out despite a working listener, and DNS to resolve shared records and an AD zone from a disposable DNS fixture. The namespace result establishes router behavior. The home-to-AWS path requires the live three-peer checks above.

[WireGuard keepalives](https://www.wireguard.com/quickstart/) · [Ubuntu nftables reference](https://manpages.ubuntu.com/manpages/noble/man8/nft.8.html) · [DNS conditional forwarding](https://manpages.ubuntu.com/manpages/noble/man8/dnsmasq.8.html)
