# Phase 03–04 validation

Local checks resumed on **2027-01-01 UTC** from commit `5ce9919`, which added the Active Directory and cluster automation.

## Linux KVM

The earlier run reached Talos maintenance on the private lab bridge. The Ubuntu gateway saw the Talos MAC address in its neighbor table, but both ICMP probes to the guest timed out. The previous operator moved the disposable Talos VM to libvirt's default NAT network, installed Talos 1.13.14, and bootstrapped one etcd member there.

The existing VM booted from its installed disk. An unauthenticated request to the Kubernetes readiness endpoint returned HTTP 401, confirming that the API listener answered. The previous Talos and Kubernetes client credentials were unavailable. A second disposable VM with fresh credentials uses the same installer and NAT network for authenticated validation.

![Direct libvirt console capture of the earlier Talos VM after booting from its installed disk](../../evidence/phase-04-talos-resumed.png)

For the new fixture, libvirt used a 20 GiB thin disk, 2 vCPUs, 6 GiB RAM, a q35 machine with host CPU passthrough, and a single VirtIO NIC on the default NAT network. The ISO boots into maintenance, then the VM boots from `/dev/vda` after installation. The test used the DHCP lease at `192.168.122.192` as both the node address and the direct Kubernetes API address, with `192.168.122.1` as the gateway.

To repeat the single-node render, obtain the disposable VM's MAC with `virsh domiflist` and its address with `virsh net-dhcp-leases`. Supply an inventory with one entry containing the VM's `name`, `address`, `mac`, and `role: controlplane`. In the [Linux bootstrap procedure](tasks-A.md#render-and-apply-the-machine-configs), use a fresh private secrets file and pass `--single-node --gateway <gateway> --endpoint <node-address>` to the renderer. Use that same address for the Talos API commands and pass `--single-node` to the Cilium installer.

The Cilium 1.20.6 chart renders two operator replicas with required pod anti-affinity by hostname. That topology fits the full lab. The installer's `--single-node` option scales the operator to one replica so the same chart can converge on the disposable fixture.

After the install reboot, the node reported `booting` and etcd reported `Preparing` while `talosctl logs machined` was already asking for the first-node bootstrap. The [runbook now uses that prompt](tasks-A.md#render-and-apply-the-machine-configs) as the cue for the one-time command. [Talos bootstrap procedure](https://docs.siderolabs.com/talos/v1.13/getting-started/getting-started)

![Direct libvirt console capture of the new Talos node displaying the first-node etcd bootstrap prompt](../../evidence/phase-04-talos-bootstrap-prompt.png)

After bootstrap, the authenticated API reported `ok` before the node registered. Talos applied its bootstrap manifests after retrying through KubePrism, after which kubelet registered the node on Kubernetes 1.36.8. Check those controller and kubelet logs if the API is healthy and the node list is still empty. [Talos control plane startup](https://docs.siderolabs.com/talos/v1.13/learn-more/control-plane)

The initial Cilium pull includes the agent, Envoy, operator, and Hubble Relay images. The four chart digests represented about 392 MiB of compressed Linux amd64 layers before any cache reuse. For a slow first install, check pod events and use `virsh domifstat` for the fixture's NIC to tell whether transfer counters are moving. Both smoke-test images were cached ahead of the probe with `talosctl image pull --namespace cri`, using the digests from the [smoke script](../../../automation/cluster-checks/verify-linux.sh) and its [Service manifest](../../../automation/cluster-checks/service.yml). BusyBox completed on the first pass. The agnhost prefetch reached its seven-minute client timeout and succeeded on a retry with a longer wait.

The first Helm wait hit its 12-minute deadline while the VM was still receiving Cilium image data. The existing Pods continued their pulls, and the first three Cilium images each took 15–16 minutes. An early retry still saw a Hubble rollout deadline. The Deployment's `Available` condition was true while its Ready replica count was zero, so the [troubleshooting procedure](troubleshooting.md) uses the Relay Pod's readiness before rerunning Helm.

### Live acceptance result

| Check | Observed result |
|---|---|
| API and node | **PASS.** Authenticated `/readyz` returned `ok`. One control-plane node was Ready on Kubernetes 1.36.8. The host used kubectl 1.36.8. |
| etcd | **PASS.** The new fixture had one voting member. |
| Cilium and Gateway API | **PASS.** Cilium 1.20.6 finished with Helm status `deployed`. The agent and operator each had one Ready replica. Gateway API 1.6.3 CRDs were applied. Route behavior remains open for the permanent cluster. |
| Hubble Relay | **PASS.** One Ready replica connected to its local Cilium peer over TLS after CoreDNS became available. Its client-facing Service was a ClusterIP. The chart's Relay server TLS option is disabled. |
| Service DNS and HTTP | **PASS.** CoreDNS returned the Service IPv4 address, the HTTP response returned the server Pod's hostname through the ClusterIP, and the temporary namespace was removed. |

![Direct libvirt capture of the running Talos node's monitor after the Cilium rollout](../../evidence/phase-04-talos-monitor.png)

![Visible Fedora terminal showing the single-node rerun, etcd membership, Cilium and Hubble readiness, and the live DNS and HTTP probe](../../evidence/phase-04-talos-acceptance.png)

The first smoke client resolved the Service through the search path but BusyBox `nslookup` exited nonzero after other suffixes returned NXDOMAIN, so the HTTP command never ran. The probe now queries the absolute IPv4 Service record and uses the qualified hostname for HTTP. The first passing run also emitted Pod Security warnings. The final run used non-root containers, dropped capabilities, and the runtime's default seccomp profile. Its terminal output had no Pod Security warnings.

### Local handoff

- On the Fedora controller, inspect `hybrid-talos-resume-cp1` with `virsh -c qemu:///system domstate hybrid-talos-resume-cp1`. It was powered off after the screenshot rerun. Start it from its installed disk and image cache with `virsh -c qemu:///system start hybrid-talos-resume-cp1` to repeat the checks. The earlier fixture `hybrid-talos-verify-cp1` was also returned to its powered-off state.
- The fresh fixture's inputs and local logs are under `lab.local/resume-fixture/`. Relative to that directory, the machine configuration directory is `machines/`, the Talos client file is `machines/talosconfig`, and the Kubernetes client file is `kubeconfig`. The pinned local tools are in `lab.local/resume-tools/`. Keep these paths private and outside Git.
- To resume after the first successful bootstrap, query `talosctl etcd members` and `kubectl get --raw=/readyz` with the fixture's client files. Get the Kubernetes context with `kubectl --kubeconfig lab.local/resume-fixture/kubeconfig config current-context`. Then follow the [Linux acceptance commands](verify.md#linux-kvm-controller), using the fixture's client files and NAT address. If setup stalls while downloading images, inspect `talosctl logs machined` and the Kubernetes pod events after the API becomes reachable.
- After the rerun, the libvirt ACPI shutdown took time to finish. A Talos shutdown request during that interval reported a drain error as the local Kubernetes API stopped responding. Libvirt then confirmed `shut off (shutdown)`. On the next boot, check scheduling with `kubectl get nodes` and uncordon the disposable fixture if it reports `SchedulingDisabled`.
- Capture the VM dashboard with `virsh -c qemu:///system screenshot hybrid-talos-resume-cp1 /tmp/phase-04-talos-console.png`. For acceptance evidence, run `kubectl`, `talosctl`, and the smoke script against the fixture in a visible terminal and capture the full terminal window. Inspect each image before copying it into `docs/evidence/`.

## Repository checks

- `bash tests/validate.sh` passed all eight Python tests, Ansible and Bash syntax checks, and OpenTofu formatting and validation for both provider roots.
- The [base commit's infrastructure CI run](https://github.com/lulililililkillah/kubernetes-Hybrid-monitoring/actions/runs/53190766239) passed Windows PowerShell 5.1 parsing and the Linux WireGuard namespace test.
- Talosctl 1.13.14 accepted the rendered configurations for three control planes and two workers with strict metal-mode validation.
- The retained Talos 1.13.14 installer volume matched the [SHA-256 recorded in Phase 02](../02-infrastructure-as-code/validation.md#media-used-for-validation).
- On 2027-01-02 UTC, the remaining Linux installer artifacts were downloaded and verified:
  - Gateway API v1.6.3 `standard-install.yaml`: SHA-256 `356c2b8e286a964dc20995435659ad1095386329974793af10bbfe3eff977fe5`.
  - Cilium 1.20.6 chart archive `cilium-1.20.6.tgz`: SHA-256 `f7039072dc5b78e038aa6327deb37f6e74f9a0a659b9a2113e9616aab750d46a` (OCI manifest digest `sha256:f80f4a768cbf51123d989f9efcb3185143b8e372d5913a4c8ac70c090b414708`).
  - k3s v1.36.8+k3s1 `install.sh`: SHA-256 `46177d4c99440b4c0311b67233823a8e8a2fc09693f6c89af1a7161e152fbfad`.

## Remaining lab checks

| Scope | Status |
|---|---|
| Permanent Linux cluster | **PASS.** The [permanent cutover](linux-cutover.md) verified five Ready nodes, three voting etcd members, Cilium and Hubble, and cross-worker DNS and ClusterIP HTTP. Application Gateway API route behavior is still open. |
| Phase 03 AD DS and PKI | **UNVERIFIED.** Run the [DC01 and hub checks](../03-active-directory-and-pki/verify.md) on the Windows Server 2025 guest and the AWS hub. |
| Windows-site kubeadm with Calico | **UNVERIFIED.** Verify Windows scheduling, DNS and service connectivity on the [mixed-OS cluster](verify.md#mixed-windows-and-linux-kubeadm-cluster). |
| AWS hub k3s | **PASS for the pilot.** The [Lightsail pilot](aws-pilot.md) passed private Linux WireGuard access, API readiness, embedded etcd snapshot listing, service DNS and ClusterIP HTTP. Windows peer enrollment remains open. |
