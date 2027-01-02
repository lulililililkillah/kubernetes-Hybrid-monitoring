# Permanent Linux cutover

The maintenance run started on **2027-01-02 UTC**. Immediately before the permanent apply, the controller measured **161.13 GiB free** on the filesystem backing the `images` libvirt pool. This is the preflight baseline for the permanent disks, separate from the earlier trial readings in [private-bridge.md](private-bridge.md#storage-gate). An updated OpenTofu plan showed 17 creates, zero changes and zero destroys, with the same reserved node addresses as the reviewed plan. The existing private SSH route returned `ok` from the AWS k3s API before any outage.

![Visible Fedora terminal showing storage, the reviewed plan, permanent addresses and private AWS readiness](../../evidence/phase-04-linux-cutover-preflight.png)

## Network and virtual machines

1. Saved a snapshot of the trial's etcd to `lab.local/linux-permanent/trial-etcd.snapshot`. Shut down the five `hybrid-capacity-*` guests and kept their disks, client configs and the libvirt network definition for rollback.
2. Detached the old gateway's private NIC only from the live guest. Confirmed private AWS readiness through the old gateway's separate uplink, disabled autostart for `hybrid-talos-verify-lan`, then stopped that network. This released `10.10.0.0/24` and the controller address at `10.10.0.254`.
3. Applied the reviewed plan to `hybrid-lab-lan` and recorded the resulting local state. It created the Ubuntu gateway and five Talos guests. The permanent network was assigned `virbr2`. The Fedora Docker `DOCKER-USER` exception permits already-bridged IPv4 packets on that bridge when both addresses are inside `10.10.0.0/24`.
4. Started the Talos VMs with the pinned ISO. DHCP leases matched all five reserved MAC addresses and addresses `10.10.0.11–13` and `10.10.0.21–22`. The cluster API VIP is `10.10.0.10`.
5. Matched the new Ubuntu gateway's Ed25519 SSH fingerprint against the public key read from a temporary copy of its libvirt disk. Added the match to a dedicated local known-hosts file and used strict SSH checking.

![Libvirt console showing the first permanent Talos control plane booting from disk and reaching the private gateway](../../evidence/phase-04-linux-permanent-talos-boot.png)

## Gateway setup

The gateway uses the same network interface names as the trial. Its router config retains the existing Linux WireGuard identity and topology. Chrony serves the private subnet from `10.10.0.1` because upstream NTP packets timed out from the Talos guests during the trial. During cutover, the gateway firewall allowed private-subnet requests to Chrony (`lab_lan_serve_ntp: true`, UDP 123) and the temporary HTTPS bootstrap cache (`lab_lan_serve_image_cache: true`, TCP 12000). Both optional Ansible inventory flags default to `false` when omitted and are shown in [inventory.example.yml](../../../automation/network/inventory.example.yml). The final steady-state inventory keeps `lab_lan_serve_ntp: true` and sets `lab_lan_serve_image_cache: false`: after acceptance the cache service was disabled and its TCP 12000 allowance was removed, while the Chrony listener remains required.

The transferred, digest-checked image cache uses the Talos CLI as its registry listener. Its first start failed because the default gateway VM CPU did not expose AMD64 v2. The gateway definition now uses host CPU passthrough, matching the Talos VM definitions. It also enables ACPI because Ubuntu halted cleanly without powering off on the original definition. Both fixes were reviewed as one in-place update to the gateway domain. The old gateway temporarily carried WireGuard over its uplink during this update.

After the gateway restart, the cache returned the pinned installer blob digest and its expected 106,343,289-byte length over HTTPS. The controller matched the gateway's existing SSH host key at the updated DHCP lease from the same uplink MAC. Chrony synchronized before the five machine configurations were applied.

The existing Linux WireGuard identity moved to the permanent gateway with only one copy of that peer active at a time. The gateway received all three 1380-byte probe replies over WireGuard. Strict private hub SSH passed, and the controller updated its local SSH and Ansible inventory to use the permanent gateway. The old gateway's peer is disabled and its former client route is saved as `trial-ssh-config`.

![Visible Fedora terminal showing the WireGuard peer move and private hub API readiness](../../evidence/phase-04-linux-gateway-cutover.png)

Through the permanent gateway, bi-directional WireGuard probes, private hub SSH, k3s API readiness, CoreDNS and ClusterIP HTTP passed. The public port check returned UDP 51820, and the embedded etcd snapshot command listed a snapshot.

![Visible Fedora terminal showing the AWS hub acceptance rerun through the permanent gateway](../../evidence/phase-04-aws-permanent-gateway-acceptance.png)

## Linux cluster acceptance

The first control plane was bootstrapped once after it reported that etcd was waiting to join. The VIP returned `ok`, and all three control planes joined as voting etcd members. The initial Helm client stopped while Cilium objects were starting, leaving the release in `pending-install`. The workloads continued progressing. Once all five nodes and the Cilium, CoreDNS and Hubble Relay workloads were ready, a Helm rollback to the same pinned revision reconciled the release and recorded revision 2 as `deployed`.

The cross-worker smoke test ran its server on `hybrid-lab-worker1` and its client on `hybrid-lab-worker2`. CoreDNS returned the Service IP, and the client received the server Pod hostname over ClusterIP HTTP. The probe removed its temporary namespace. Gateway API 1.6.3 CRDs are installed. Application Gateway API route behavior remains a separate check.

All five nodes accepted the steady-state Talos configuration without a reboot. It removes the temporary mirror and its CA and keeps the gateway as the NTP source. After disabling the gateway cache service and removing its firewall allowance, worker 1 pulled `registry.k8s.io/pause:3.10.1` and the cross-worker probe passed again.

![Visible Fedora terminal showing five Ready Talos nodes, three voting etcd members, and the passing cross-worker smoke test](../../evidence/phase-04-linux-permanent-acceptance.png)

![Libvirt console showing the first permanent control plane running with a healthy kubelet and holding the API VIP](../../evidence/phase-04-linux-permanent-talos-ready.png)

The six permanent disks allocated **10.72 GiB** in total at acceptance. Immediately after the install and probe, the shared filesystem had **148.38 GiB free**, down from the **161.13 GiB** preflight reading above (a **12.75 GiB** drop in free space across the shared filesystem during the build). The earlier trial-phase readings of **162.41 GiB** and about **156 GiB** in [private-bridge.md](private-bridge.md#storage-gate) precede this cutover. The 160 GiB target applied to the pre-build reading. The post-apply OpenTofu plan reported no changes, and the Fedora bridge rule service was active.

![Visible Fedora terminal showing thin disk allocation, free space, the active bridge and the saved no-change plan result](../../evidence/phase-04-linux-permanent-storage.png)

## Resume on the Fedora controller

- Use `lab.local/linux-permanent/libvirt.tfstate` with the local provider root at `infra/libvirt`. The reviewed plan and apply output are `cutover.tfplan` and `cutover-apply.log` in that directory. Generate a fresh plan before further changes.
- The controller's active SSH config is `lab.local/aws-pilot/ssh-config`. Run `ssh -F lab.local/aws-pilot/ssh-config hybrid-lab-linux` for the gateway and use `hybrid-lab-hub` in the same config for private AWS management. If the gateway lease changes, look up MAC `52:54:00:20:01:01` with `virsh -c qemu:///system net-dhcp-leases default --mac 52:54:00:20:01:01`. Update the gateway address and verify the existing SSH host-key pin.
- Keep the generated `talos-steady/` machine configurations, client files, trial etcd snapshot and gateway config private. The kubeconfig is `lab.local/linux-permanent/kubeconfig`. The new cluster has its own secrets. The saved snapshot belongs to the trial. For a controller restart, bring up the permanent LAN and gateway before starting the five Talos guests, then run the [live acceptance checks](verify.md#linux-kvm-controller).
- Confirm the permanent bridge with `virsh -c qemu:///system net-info hybrid-lab-lan`. The Fedora persistence unit `hybrid-lab-libvirt-bridge.service` resolves that bridge when Docker starts. To install it on this controller, copy `automation/network/fedora-libvirt-bridge.sh` to `/usr/local/sbin/hybrid-lab-libvirt-bridge` with mode `0755`, copy the matching service file to `/etc/systemd/system/` with mode `0644`, then run `sudo systemctl daemon-reload` and `sudo systemctl enable --now hybrid-lab-libvirt-bridge.service`. Verify its status and the matching rule with `sudo iptables -S DOCKER-USER`.
- To roll back the network, stop the permanent Talos guests and release `hybrid-lab-lan` before enabling `hybrid-talos-verify-lan`. Disable permanent LAN autostart before enabling trial LAN autostart to keep the two networks from claiming the same address on reboot. Use `lab.local/linux-permanent/trial-network.xml` and `trial-gateway-interfaces.txt` to confirm the original network and private NIC. If the old gateway is still online over its uplink, reattach the private NIC live with `virsh -c qemu:///system attach-interface hybrid-bridge-check-a --type network --source hybrid-talos-verify-lan --model virtio --mac 52:54:00:f4:62:61 --live`. Stop WireGuard on the permanent gateway before re-enabling it on the trial gateway. Test private AWS SSH and k3s readiness after moving the peer. Start the trial guests from their retained disks. Restart the trial's HTTPS cache if needed. Reuse the existing trial etcd and client configs.
