import base64
from ipaddress import ip_address, ip_network
from itertools import combinations
from pathlib import Path
import unittest

from jinja2 import Environment, FileSystemLoader, StrictUndefined
import yaml


ROOT = Path(__file__).resolve().parents[1]
NETWORK = ROOT / "automation" / "network"
TOPOLOGY = yaml.safe_load((NETWORK / "topology.yml").read_text())
TEMPLATES = Environment(
    loader=FileSystemLoader(NETWORK / "templates"),
    undefined=StrictUndefined,
    trim_blocks=True,
    keep_trailing_newline=True,
    autoescape=False,
)
TEMPLATES.filters["b64decode"] = lambda value: base64.b64decode(value).decode()


def render(template, site, private_key, public_keys, endpoint):
    return TEMPLATES.get_template(template).render(
        **TOPOLOGY,
        lab_site=site,
        lab_node=TOPOLOGY["lab_topology"][site],
        lab_peer_sites=[peer for peer in public_keys if peer != site],
        lab_peer_public_keys=public_keys,
        lab_key={"content": base64.b64encode(private_key.encode()).decode()},
        lab_hub_endpoint=endpoint,
        lab_lan_interface="lablan0",
        lab_wan_interface="labwan0",
        lab_dns_upstreams=["192.0.2.1"],
    )


class TopologyTests(unittest.TestCase):
    def setUp(self):
        # These values are parser fixtures. The live test generates temporary keypairs.
        self.public = dict.fromkeys(("hub", "linux", "windows"), "A" * 43 + "=")
        self.private = "B" * 43 + "="

    def render(self, template, site):
        return render(template, site, self.private, self.public, "hub.example.test")

    def test_distinct_networks_and_hosts(self):
        nodes = TOPOLOGY["lab_topology"]
        overlay = ip_network("10.200.0.0/24")
        self.assertEqual(len({node["overlay"] for node in nodes.values()}), 3)
        self.assertTrue(all(ip_address(node["overlay"]) in overlay for node in nodes.values()))
        lans = [ip_network(nodes[site]["lan"]) for site in ("linux", "windows")]
        self.assertFalse(any(a.overlaps(b) for a, b in combinations([overlay, *lans], 2)))
        for site in ("linux", "windows"):
            self.assertIn(ip_address(nodes[site]["gateway"]), ip_network(nodes[site]["lan"]))

    def test_wireguard_routes_bound_to_each_peer(self):
        hub = self.render("wg0.conf.j2", "hub")
        self.assertIn("AllowedIPs = 10.200.0.2/32, 10.10.0.0/24\n", hub)
        self.assertIn("AllowedIPs = 10.200.0.3/32, 10.20.0.0/24\n", hub)
        self.assertNotIn("Endpoint", hub)
        for site, remote in [("linux", "10.200.0.3/32, 10.20.0.0/24"),
                             ("windows", "10.200.0.2/32, 10.10.0.0/24")]:
            with self.subTest(site=site):
                spoke = self.render("wg0.conf.j2", site)
                self.assertIn(f"AllowedIPs = 10.200.0.1/32, {remote}\n", spoke)
                self.assertIn("Endpoint = hub.example.test:51820\n", spoke)
                self.assertIn("PersistentKeepalive = 25\n", spoke)
                self.assertNotIn("0.0.0.0/0", spoke)

    def test_nat_is_scoped_to_spoke_uplink(self):
        self.assertNotIn("masquerade", self.render("rules.nft.j2", "hub"))
        for site in ("linux", "windows"):
            with self.subTest(site=site):
                rules = self.render("rules.nft.j2", site)
                self.assertRegex(rules, r'iifname "lablan0" oifname "labwan0" .* masquerade')
                self.assertIn('iifname "wg0" counter drop', rules)
                self.assertIn('oifname "wg0" counter drop', rules)

    def test_dns_listeners_and_ad_forwarding(self):
        for site, addresses in (("hub", "10.200.0.1"), ("linux", "10.200.0.2,10.10.0.1"),
                                ("windows", "10.200.0.3,10.20.0.1")):
            with self.subTest(site=site):
                dns = self.render("dnsmasq.conf.j2", site)
                self.assertIn(f"listen-address={addresses}\n", dns)
                self.assertIn("server=/ad.lab.test/10.20.0.10\n", dns)
                self.assertIn("host-record=invoice.lab.test,10.20.0.21\n", dns)
