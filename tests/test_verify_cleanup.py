import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / "automation" / "cluster-checks" / "verify-linux.sh"

MOCK_KUBECTL = """#!/usr/bin/env python3
import json
import os
from pathlib import Path
import sys

mode = os.environ["MOCK_MODE"]
state_path = Path(os.environ["MOCK_STATE"])
log_path = Path(os.environ["MOCK_LOG"])
args = sys.argv[1:]
rest = args[4:]

with log_path.open("a") as handle:
    handle.write(json.dumps(args) + "\\n")

state = json.loads(state_path.read_text()) if state_path.exists() else {}
namespace = state.get("namespace")

def save():
    state_path.write_text(json.dumps(state))

def fail(message, code=1):
    print(message, file=sys.stderr)
    sys.exit(code)

if rest[:1] == ["get"] and "--raw=/readyz" in rest:
    print("ok")
    sys.exit(0)

if rest[:1] == ["wait"] and "node" in rest:
    sys.exit(0)

if rest[:2] == ["create", "namespace"]:
    state["namespace"] = rest[2]
    save()
    print("namespace/" + rest[2] + " created")
    sys.exit(0)

if rest[:2] == ["delete", "namespace"]:
    if mode in ("cleanup_delete_fails", "fail_probe_cleanup_fails"):
        fail("delete failed")
    if mode in ("delete_delayed", "delete_leaves_namespace"):
        sys.exit(0)
    state.pop("namespace", None)
    save()
    sys.exit(0)

if rest[:2] == ["get", "namespace"]:
    if mode == "get_warns":
        print("Warning: simulated API warning", file=sys.stderr)
    if state.get("namespace"):
        print("namespace/" + state["namespace"])
    sys.exit(0)

if rest[:1] == ["wait"] and any(item.startswith("namespace/") for item in rest):
    if mode == "delete_leaves_namespace":
        fail("timed out waiting for delete")
    state.pop("namespace", None)
    save()
    sys.exit(0)

if rest[:1] == ["-n"]:
    command = rest[2:]
    if command[:1] == ["apply"] or command[:1] == ["rollout"] or command[:1] == ["run"] or command[:1] == ["logs"]:
        if command[:1] == ["logs"]:
            print("smoke-server-abc")
        sys.exit(0)
    if command[:1] == ["wait"] and "pod/smoke-client" in command:
        if mode in ("fail_probe", "fail_probe_cleanup_fails"):
            fail("timed out waiting for the condition", 37)
        sys.exit(0)
    if command[:1] == ["get"] and "pods" in command:
        print("NAME PHASE")
        sys.exit(0)

fail("unexpected kubectl invocation: " + " ".join(args))
"""


class VerifyLinuxCleanupTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.bin = Path(self.temp.name) / "bin"
        self.bin.mkdir()
        kubectl = self.bin / "kubectl"
        kubectl.write_text(MOCK_KUBECTL)
        kubectl.chmod(0o755)
        self.state = Path(self.temp.name) / "state.json"
        self.log = Path(self.temp.name) / "kubectl.log"

    def run_script(self, mode):
        env = os.environ.copy()
        env["PATH"] = f"{self.bin}:{env['PATH']}"
        env["MOCK_MODE"] = mode
        env["MOCK_STATE"] = str(self.state)
        env["MOCK_LOG"] = str(self.log)
        return subprocess.run(
            ["bash", str(SCRIPT), "/dev/null", "mock-context"],
            env=env,
            text=True,
            capture_output=True,
            timeout=20,
        )

    def invocations(self):
        return [json.loads(line) for line in self.log.read_text().splitlines()]

    def delete_invocations(self):
        return [args for args in self.invocations() if args[4:6] == ["delete", "namespace"]]

    def namespace_state(self):
        if not self.state.exists():
            return None
        return json.loads(self.state.read_text()).get("namespace")

    def test_success_waits_for_and_verifies_namespace_deletion(self):
        result = self.run_script("success")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("temporary namespace cleanup", result.stdout)
        self.assertIsNone(self.namespace_state())
        deletes = self.delete_invocations()
        self.assertEqual(len(deletes), 1)
        self.assertIn("--ignore-not-found", deletes[0])
        self.assertIn("--wait=true", deletes[0])
        self.assertIn("--request-timeout=20s", deletes[0])
        gets = [args for args in self.invocations()
                if args[4:6] == ["get", "namespace"] and "--ignore-not-found" in args]
        self.assertEqual(len(gets), 1)

    def test_absent_namespace_with_api_warning_still_passes(self):
        result = self.run_script("get_warns")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("simulated API warning", result.stderr)
        self.assertIn("temporary namespace cleanup", result.stdout)
        self.assertIsNone(self.namespace_state())

    def test_verifies_delayed_namespace_deletion(self):
        result = self.run_script("delete_delayed")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("temporary namespace cleanup", result.stdout)
        self.assertIsNone(self.namespace_state())
        waits = [args for args in self.invocations()
                 if args[4:5] == ["wait"] and any("namespace/" in arg for arg in args)]
        self.assertEqual(len(waits), 1)

    def test_failed_probe_cleans_up_and_preserves_failure(self):
        result = self.run_script("fail_probe")
        self.assertEqual(result.returncode, 37)
        self.assertNotIn("PASS:", result.stdout)
        self.assertIsNone(self.namespace_state())
        self.assertEqual(len(self.delete_invocations()), 1)

    def test_cleanup_failure_fails_successful_probe(self):
        result = self.run_script("cleanup_delete_fails")
        self.assertEqual(result.returncode, 1)
        self.assertNotIn("PASS:", result.stdout)
        self.assertIn("could not delete namespace", result.stderr)

    def test_namespace_still_present_fails_probe(self):
        result = self.run_script("delete_leaves_namespace")
        self.assertEqual(result.returncode, 1)
        self.assertNotIn("PASS:", result.stdout)
        self.assertIn("was not deleted", result.stderr)

    def test_failed_probe_preserves_original_status_when_cleanup_fails(self):
        result = self.run_script("fail_probe_cleanup_fails")
        self.assertEqual(result.returncode, 37)
        self.assertNotIn("PASS:", result.stdout)
        self.assertIn("could not delete namespace", result.stderr)


if __name__ == "__main__":
    unittest.main()
