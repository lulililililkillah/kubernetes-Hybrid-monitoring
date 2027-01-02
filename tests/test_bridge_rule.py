import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / "automation" / "network" / "fedora-libvirt-bridge.sh"

MOCK_VIRSH = """#!/usr/bin/env bash
printf 'Name:           hybrid-lab-lan\\n'
printf 'Active:         yes\\n'
printf 'Bridge:         %s\\n' "${MOCK_BRIDGE:-virbr2}"
"""

MOCK_IPTABLES = """#!/usr/bin/env python3
import json
import os
from pathlib import Path
import sys

state_path = Path(os.environ["IPTABLES_STATE"])
args = sys.argv[1:]
if args[:3] != ["-w", "5", "-S"] and len(args) < 4:
    sys.exit(2)
if args[:2] != ["-w", "5"]:
    sys.exit(2)
command = args[2]
chain = args[3] if len(args) >= 4 else "DOCKER-USER"
rest = args[4:]
rules = json.loads(state_path.read_text()) if state_path.exists() else []

def save():
    state_path.write_text(json.dumps(rules))

if command == "-S":
    for rule in rules:
        rendered = []
        previous = None
        for token in rule:
            rendered.append(f'"{token}"' if previous == "--comment" else token)
            previous = token
        print("-A " + chain + " " + " ".join(rendered))
    sys.exit(0)
if command == "-C":
    sys.exit(0 if rest in rules else 1)
if command == "-I":
    if os.environ.get("IPTABLES_INSERT_FAIL"):
        sys.exit(77)
    if len(rest) < 2 or rest[0] != "1":
        sys.exit(2)
    rules.insert(0, rest[1:])
    save()
    sys.exit(0)
if command == "-D":
    if rest in rules:
        rules.remove(rest)
        save()
        sys.exit(0)
    sys.exit(1)
sys.exit(2)
"""


class BridgeRuleTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.bin = Path(self.temp.name) / "bin"
        self.bin.mkdir()
        for name, content in (("virsh", MOCK_VIRSH), ("iptables", MOCK_IPTABLES)):
            path = self.bin / name
            path.write_text(content)
            path.chmod(0o755)
        self.state = Path(self.temp.name) / "rules.json"
        self.state.write_text("[]")
        self.env = os.environ.copy()
        self.env["PATH"] = f"{self.bin}:{self.env['PATH']}"
        self.env["IPTABLES_STATE"] = str(self.state)
        self.env["MOCK_BRIDGE"] = "virbr2"

    def run_script(self, *args, bridge=None):
        env = self.env.copy()
        if bridge is not None:
            env["MOCK_BRIDGE"] = bridge
        return subprocess.run(
            ["bash", str(SCRIPT), *args],
            env=env,
            text=True,
            capture_output=True,
            timeout=15,
        )

    def rules(self):
        return json.loads(self.state.read_text())

    def test_inserts_rule_and_is_idempotent(self):
        first = self.run_script()
        self.assertEqual(first.returncode, 0, first.stderr)
        self.assertEqual(len(self.rules()), 1)
        rule = self.rules()[0]
        self.assertEqual(rule[rule.index("-i") + 1], "virbr2")
        second = self.run_script()
        self.assertEqual(second.returncode, 0, second.stderr)
        self.assertEqual(len(self.rules()), 1)

    def test_replaces_rule_after_bridge_change(self):
        self.assertEqual(self.run_script().returncode, 0)
        changed = self.run_script(bridge="virbr9")
        self.assertEqual(changed.returncode, 0, changed.stderr)
        rules = self.rules()
        self.assertEqual(len(rules), 1)
        self.assertEqual(rules[0][rules[0].index("-i") + 1], "virbr9")

    def test_insert_failure_preserves_the_installed_rule(self):
        self.assertEqual(self.run_script().returncode, 0)
        existing = self.rules()
        self.env["IPTABLES_INSERT_FAIL"] = "1"
        unchanged = self.run_script()
        self.assertEqual(unchanged.returncode, 0, unchanged.stderr)
        changed = self.run_script(bridge="virbr9")
        self.assertEqual(changed.returncode, 77, changed.stderr)
        self.assertEqual(self.rules(), existing)

    def test_leaves_unrelated_rules_during_refresh_and_cleanup(self):
        self.assertEqual(self.run_script().returncode, 0)
        desired = self.rules()[0]
        unrelated = ["-m", "comment", "--comment", "another-service", "-j", "ACCEPT"]
        self.state.write_text(json.dumps([desired, unrelated]))
        self.assertEqual(self.run_script().returncode, 0)
        self.assertEqual(self.rules(), [desired, unrelated])
        self.assertEqual(self.run_script("--cleanup").returncode, 0)
        self.assertEqual(self.rules(), [unrelated])

    def test_cleanup_removes_tagged_rules(self):
        self.assertEqual(self.run_script().returncode, 0)
        cleaned = self.run_script("--cleanup")
        self.assertEqual(cleaned.returncode, 0, cleaned.stderr)
        self.assertEqual(self.rules(), [])

    def test_rejects_unknown_argument(self):
        result = self.run_script("--unexpected")
        self.assertEqual(result.returncode, 2)


if __name__ == "__main__":
    unittest.main()
