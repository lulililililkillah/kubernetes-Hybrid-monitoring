from copy import deepcopy
from ipaddress import IPv4Address
import unittest

from automation.talos.render import get_node_patch, load_topology


GATEWAY = IPv4Address("10.10.0.1")
NODES = {
    f"{role}{index}": {
        "name": f"lab-{role}{index}",
        "address": f"10.10.0.{base + index}",
        "mac": f"52:54:00:20:03:{base + index:02x}",
        "role": role,
    }
    for role, base, count in (("controlplane", 10, 3), ("worker", 20, 2))
    for index in range(1, count + 1)
}


class TalosTopologyTests(unittest.TestCase):
    def test_ha_renders_a_vip_only_on_control_planes(self):
        endpoint = "10.10.0.10"
        lan = load_topology(NODES, GATEWAY, endpoint, False)
        for node in NODES.values():
            with self.subTest(role=node["role"]):
                patch = get_node_patch(node, GATEWAY, endpoint, lan, False)
                adapter = patch["machine"]["network"]["interfaces"][0]
                self.assertEqual(adapter["addresses"], [f'{node["address"]}/24'])
                self.assertEqual(adapter["routes"][0]["gateway"], str(GATEWAY))
                self.assertEqual("vip" in adapter, node["role"] == "controlplane")
                self.assertFalse(patch["cluster"]["allowSchedulingOnControlPlanes"])
                self.assertEqual(patch["cluster"]["network"]["cni"]["name"], "none")
                self.assertTrue(patch["cluster"]["proxy"]["disabled"])

    def test_single_node_uses_its_address_without_a_vip(self):
        node = NODES["controlplane1"]
        lan = load_topology({"cp1": node}, GATEWAY, node["address"], True)
        patch = get_node_patch(node, GATEWAY, node["address"], lan, True)
        self.assertNotIn("vip", patch["machine"]["network"]["interfaces"][0])
        self.assertTrue(patch["cluster"]["allowSchedulingOnControlPlanes"])

    def test_rejects_vip_collision_and_duplicate_addresses(self):
        with self.assertRaises(ValueError):
            load_topology(NODES, GATEWAY, "10.10.0.11", False)
        nodes = deepcopy(NODES)
        nodes["worker1"]["address"] = nodes["worker2"]["address"]
        with self.assertRaisesRegex(ValueError, "unique"):
            load_topology(nodes, GATEWAY, "10.10.0.10", False)

    def test_rejects_reserved_or_outside_management_addresses(self):
        for address in ("10.10.0.1", "10.10.0.254", "10.20.0.11"):
            with self.subTest(address=address), self.assertRaises(ValueError):
                load_topology(NODES, GATEWAY, address, False)
