import os
from pathlib import Path
import subprocess
import tempfile
import unittest

import yaml


ROOT = Path(__file__).resolve().parents[1]
INSTALL_CILIUM = ROOT / "automation" / "talos" / "install-cilium.sh"
K3S_INSTALL = ROOT / "automation" / "k3s" / "install.yml"

GATEWAY_API_SHA256 = "356c2b8e286a964dc20995435659ad1095386329974793af10bbfe3eff977fe5"
CILIUM_CHART_SHA256 = "f7039072dc5b78e038aa6327deb37f6e74f9a0a659b9a2113e9616aab750d46a"
K3S_INSTALLER_SHA256 = "46177d4c99440b4c0311b67233823a8e8a2fc09693f6c89af1a7161e152fbfad"

MOCK_CURL = """#!/usr/bin/env python3
import os
from pathlib import Path
import sys

args = sys.argv[1:]
with Path(os.environ["MOCK_LOG"]).open("a") as handle:
    handle.write("curl " + " ".join(args) + "\\n")
Path(args[args.index("--output") + 1]).write_text("mock gateway manifest\\n")
"""

MOCK_HELM = """#!/usr/bin/env python3
import os
from pathlib import Path
import sys

args = sys.argv[1:]
with Path(os.environ["MOCK_LOG"]).open("a") as handle:
    handle.write("helm " + " ".join(args) + "\\n")
if args[:1] == ["pull"]:
    destination = Path(args[args.index("--destination") + 1])
    version = args[args.index("--version") + 1]
    (destination / f"cilium-{version}.tgz").write_text("mock chart\\n")
"""

MOCK_KUBECTL = """#!/usr/bin/env python3
import os
from pathlib import Path
import sys

args = sys.argv[1:]
with Path(os.environ["MOCK_LOG"]).open("a") as handle:
    handle.write("kubectl " + " ".join(args) + "\\n")
"""

MOCK_SHA256SUM = """#!/usr/bin/env python3
import os
from pathlib import Path
import sys

path = Path(sys.argv[-1])
mismatch = os.environ.get("MOCK_MISMATCH", "")
if path.name == "gateway-api-1.6.3-standard-install.yaml":
    digest = "0" * 64 if mismatch == "gateway" else "356c2b8e286a964dc20995435659ad1095386329974793af10bbfe3eff977fe5"
elif path.name == "cilium-1.20.6.tgz":
    digest = "0" * 64 if mismatch == "chart" else "f7039072dc5b78e038aa6327deb37f6e74f9a0a659b9a2113e9616aab750d46a"
else:
    sys.stderr.write(f"unexpected sha256sum target: {path}\\n")
    sys.exit(2)
with Path(os.environ["MOCK_LOG"]).open("a") as handle:
    handle.write(f"sha256sum {path.name}\\n")
print(f"{digest}  {path}")
"""


class InstallCiliumArtifactTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.bin = Path(self.temp.name) / "bin"
        self.bin.mkdir()
        for name, content in (
            ("curl", MOCK_CURL),
            ("helm", MOCK_HELM),
            ("kubectl", MOCK_KUBECTL),
            ("sha256sum", MOCK_SHA256SUM),
        ):
            path = self.bin / name
            path.write_text(content)
            path.chmod(0o755)
        self.log = Path(self.temp.name) / "commands.log"

    def run_script(self, mismatch=""):
        env = os.environ.copy()
        env["PATH"] = f"{self.bin}:{env['PATH']}"
        env["MOCK_LOG"] = str(self.log)
        env["MOCK_MISMATCH"] = mismatch
        return subprocess.run(
            ["bash", str(INSTALL_CILIUM), "/dev/null", "mock-context"],
            env=env,
            text=True,
            capture_output=True,
            timeout=20,
        )

    def commands(self):
        if not self.log.exists():
            return []
        return self.log.read_text().splitlines()

    def test_verifies_downloaded_artifacts_before_install(self):
        result = self.run_script()
        self.assertEqual(result.returncode, 0, result.stderr)
        commands = self.commands()
        self.assertEqual(
            [line for line in commands if line.startswith("sha256sum ")],
            [
                "sha256sum gateway-api-1.6.3-standard-install.yaml",
                "sha256sum cilium-1.20.6.tgz",
            ],
        )
        kubectl = [line for line in commands if line.startswith("kubectl ")][0]
        self.assertIn("gateway-api-1.6.3-standard-install.yaml", kubectl)
        self.assertNotIn("https://", kubectl)
        helm_pull = [line for line in commands
                     if line.startswith("helm pull ")][0]
        self.assertIn("--version 1.20.6", helm_pull)
        helm_upgrade = [line for line in commands
                        if line.startswith("helm upgrade ")][0]
        self.assertIn("cilium-1.20.6.tgz", helm_upgrade)
        self.assertNotIn("oci://", helm_upgrade)
        for line in commands:
            if "gateway-api-1.6.3-standard-install.yaml" in line and line.startswith("kubectl "):
                workdir = line.split("gateway-api-1.6.3-standard-install.yaml")[0].split()[-1]
                self.assertFalse(Path(workdir).exists())

    def test_rejects_gateway_api_checksum_mismatch(self):
        result = self.run_script("gateway")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Checksum mismatch", result.stderr)
        self.assertIn("gateway-api-1.6.3-standard-install.yaml", result.stderr)
        commands = self.commands()
        self.assertFalse(any(line.startswith("kubectl ") for line in commands))
        self.assertFalse(any(line.startswith("helm ") for line in commands))

    def test_rejects_cilium_chart_checksum_mismatch(self):
        result = self.run_script("chart")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Checksum mismatch", result.stderr)
        self.assertIn("cilium-1.20.6.tgz", result.stderr)
        commands = self.commands()
        self.assertTrue(any(line.startswith("helm pull ") for line in commands))
        self.assertFalse(any(line.startswith("kubectl ") for line in commands))
        self.assertFalse(any(line.startswith("helm upgrade ") for line in commands))


class K3sInstallerChecksumTests(unittest.TestCase):
    def test_installer_download_uses_pinned_checksum(self):
        play = yaml.safe_load(K3S_INSTALL.read_text())[0]
        self.assertEqual(play["vars"]["lab_k3s_installer_sha256"], K3S_INSTALLER_SHA256)
        task = next(task for task in play["tasks"]
                    if task["name"] == "Download the installer from the same release tag")
        self.assertEqual(
            task["ansible.builtin.get_url"]["checksum"],
            "sha256:{{ lab_k3s_installer_sha256 }}",
        )


if __name__ == "__main__":
    unittest.main()
