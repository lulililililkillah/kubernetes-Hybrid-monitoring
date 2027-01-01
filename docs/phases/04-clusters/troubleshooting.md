# Troubleshoot Phase 04

| Symptom | Check next |
|---|---|
| Talos reboots very early or sees no usable virtual NIC | Inspect the console and inactive libvirt XML. Confirm host-passthrough CPU and ACPI/APIC are present. Check that the ISO checksum matches the approved release. |
| The Linux controller reaches Talos maintenance, but Talos cannot reach the Ubuntu gateway | Test guest-to-guest ICMP and DNS both ways on the private bridge. Inspect bridge forwarding, the host firewall and Docker-managed forwarding rules with the host owner's privileged access. A working host-to-guest connection does not prove guest-to-guest forwarding. Keep changes scoped to the lab bridge and verify the resulting policy. |
| Talos stays in `installing` | Read `talosctl logs machined` and `talosctl get routes` with the selected talosconfig and endpoint. Verify the gateway resolver, the HTTPS path to the image registry and the target disk. |
| Talos bootstrap returns `FailedPrecondition` | Wait for the install reboot and the etcd service on the selected first control plane. Inspect machine status. Once bootstrap has succeeded, use read-only status checks instead of invoking it again. |
| API runs but nodes stay NotReady | Inspect CNI Pod logs and events. Confirm the Cilium chart sees KubePrism on port 7445 and the Gateway API CRDs serve the expected versions. |
| Windows starts pulling an incompatible image | Compare the OS build, the published image platform and the process-isolation pairing. Keep the node cordoned while diagnosing. |
| Calico Windows node cannot run kube-proxy | Check Linux Calico readiness and Typha placement first, then Windows HNS, containerd, HostProcess events and the pinned kube-proxy image. The single-Linux-worker layout needs an actual convergence check. |
| k3s hub API never reaches ready | Inspect `sudo journalctl -u k3s` on the hub, confirm `wg0` exists before startup, and verify local disk, memory and the selected node address. |
