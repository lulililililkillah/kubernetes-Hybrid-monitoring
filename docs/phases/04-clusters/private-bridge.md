# Linux private bridge and capacity follow-up

The checks began on **2027-01-01 UTC** and continued on January 2. The original Linux acceptance run used libvirt NAT. This follow-up reproduced and fixed the traffic drop on the isolated bridge.

## What blocked the bridge

Two disposable Ubuntu 24.04 guests used `10.10.0.1` and `10.10.0.11` on `hybrid-talos-verify-lan`. SSH to their second NICs provided a separate management path. ICMP and DNS from the Fedora controller reached the guests. ICMP between the guests lost both packets in each direction, and a DNS query to `10.10.0.1` timed out even though the controller received the correct answer. A packet capture on both private taps showed each echo request on the source tap alone. Both bridge ports were forwarding at layer 2.

![Fedora terminal showing the recorded failing guest-to-guest probes and source-only packet capture](../../evidence/phase-04-bridge-baseline.png)

Host inspection found bridge IPv4 netfilter enabled. Libvirt and firewalld allowed same-bridge traffic, but Docker's iptables-nft `FORWARD` chain had a DROP policy and its `DOCKER-USER` rules covered `virbr0` alone. The test added a runtime IPv4 exception using the supported Docker user chain. It matches packets bridged within `virbr1` whose source and destination are both in `10.10.0.0/24`. [Docker with iptables](https://docs.docker.com/engine/network/firewall-iptables/)

On this Fedora test host, first confirm the bridge name with `virsh -c qemu:///system net-info hybrid-talos-verify-lan` and inspect `sudo iptables -S FORWARD` and `sudo iptables -S DOCKER-USER`. Reapply the same rule after confirming that the intended bridge is still `virbr1` and the Docker firewall backend is still iptables.

```bash
rule=(-i virbr1 -o virbr1 -s 10.10.0.0/24 -d 10.10.0.0/24
      -m physdev --physdev-is-bridged
      -m comment --comment hybrid-lab-bridge-check -j ACCEPT)
sudo iptables -w 5 -C DOCKER-USER "${rule[@]}" ||
    sudo iptables -w 5 -I DOCKER-USER 1 "${rule[@]}"
```

Remove this exact runtime exception with `sudo iptables -w 5 -D DOCKER-USER "${rule[@]}"` when the isolated test network is retired. The command affects this host only. Check the active rules after a Docker restart or host reboot, and resolve the permanent libvirt network's bridge name before applying a permanent rule.

After the rule was inserted, both directions returned two replies, the DNS query returned `10.10.0.1`, and the capture showed the echo requests crossing both taps. A separate diskless boot from the checksum-verified Talos 1.13.14 ISO received `10.10.0.12` by DHCP. Its maintenance API replied and the Ubuntu guest received three ICMP replies from it. The diskless boot had no internet route until a machine configuration supplied one.

![Fedora terminal showing the recorded passing probes and packets crossing both taps](../../evidence/phase-04-bridge-fixed.png)

The terminal images above display the saved probe logs and packets read directly from the original captures. Reuse those recordings for before-and-after evidence so the forwarding rule can stay in place on the running trial.

![Direct libvirt console showing Talos maintenance on the isolated network](../../evidence/phase-04-talos-private.png)

## Storage and five-node trial

The initial host check showed about 72 GiB free. The persistent libvirt pools share the same Btrfs filesystem. In the capacity trial, five named `hybrid-capacity-*` guests used 10 GiB thin disks, with 2.5 GiB RAM for each control plane and 2 GiB for each worker. The existing Ubuntu test gateway had an 8 GiB thin disk. The trial uses addresses `10.10.0.31–33` and `10.10.0.41–42`, gateway `10.10.0.1`, and API VIP `10.10.0.10`. These are trial node addresses. The [capacity plan](../../00-architecture/capacity.md) retains the 160 GiB target for the comfortable layout. [Talos 1.13 system requirements](https://docs.siderolabs.com/talos/v1.13/getting-started/system-requirements)

The pinned OCI images were downloaded once and served by a TLS-enabled cache on the test gateway. Each trial machine trusts the cache CA. The first installer retries failed on one blob whose actual size was 8,617,984 bytes while its manifest expected 106,343,289 bytes. A SHA-256 scan of the flat cache found that one mismatch. The layer was fetched again from GHCR with Skopeo, checked against its pinned SHA-256, and replaced atomically on the gateway. [Talos image-cache mirror](https://docs.siderolabs.com/talos/v1.13/configure-your-talos-cluster/images-container-runtime/image-cache-registry-mirror)

![Fedora terminal showing the recorded blob sizes, a fresh SHA-256 check, and the mirror's current HTTPS headers](../../evidence/phase-04-talos-cache-repair.png)

The external NTP queries from Talos timed out. The disposable gateway synchronized Chrony with an upstream server and served NTP on `10.10.0.1` for the trial subnet. The five disks still held only QCOW2 metadata, so the trial guests were reset and the strictly validated configs in `capacity-timed/` were applied. The first control plane booted from disk and etcd was bootstrapped once. The issued kubeconfig returned `ok` from `/readyz` on the VIP. Gateway API 1.6.3 was applied.

On the restart, the gateway's HTTPS mirror needed to be restarted and the host's runtime bridge exception needed to be restored. The earlier Cilium release was left in `pending-install` without a healthy CNI. With the mirror reachable again, the incomplete trial release was removed and the pinned Cilium 1.20.6 chart was reapplied in multi-node mode.

| Check | Trial outcome |
|---|---|
| API VIP and nodes | **PASS.** `10.10.0.10:6443` returned `ok` and all five Talos 1.13.14 nodes were Ready on Kubernetes 1.36.8. |
| etcd | **PASS.** Three voting members returned after the reboot. |
| Cilium, Hubble, and CoreDNS | **PASS.** The Cilium DaemonSet and Hubble Relay and CoreDNS Deployments completed rollout. |
| Cross-worker DNS and HTTP | **PASS.** The client on worker 2 resolved the Service and retrieved the server hostname through the ClusterIP from worker 1. The temporary namespace was deleted. |

![Live controller terminal showing five Ready nodes, three etcd voters, and cross-worker service DNS and HTTP](../../evidence/phase-04-five-node-acceptance.png)

### Storage gate

During this earlier five-node trial phase, before the permanent cutover, the libvirt filesystem reported **162.41 GiB free** before the trial restart. With the running trial's image caches populated, the five Talos QCOW2 disks allocated about **9.5 GiB** in total, and the gateway allocated another **1.5 GiB**. At that point the filesystem had about **156 GiB free**. The screenshot below records a later trial-phase reading of about **154 GiB free**. These trial measurements precede the permanent preflight and post-acceptance readings in [linux-cutover.md](linux-cutover.md). The trial qualifies startup on the smaller layout. The subsequent permanent build passed its own pre-build capacity check. Measure the shared filesystem again as workloads grow.

![Fedora terminal showing a fresh libvirt filesystem reading of about 154 GiB free and the 160 GiB target](../../evidence/phase-04-storage-capacity.png)

### Permanent OpenTofu plan

The retained Ubuntu cloud QCOW2 and Talos ISO matched the Phase 02 checksums. OpenTofu 1.13.14 produced a create-only plan with 17 additions. It includes one Ubuntu gateway and the five Talos guests at the design addresses `10.10.0.11–13` and `10.10.0.21–22`. The reviewed plan and local inputs are in `lab.local/linux-permanent/`.

![Fedora terminal showing the saved create-only plan, planned Talos addresses, and a fresh filesystem capacity check](../../evidence/phase-04-permanent-linux-plan.png)

The permanent network and the trial use the same `10.10.0.0/24` prefix and gateway address. The [permanent cutover](linux-cutover.md) records when the trial LAN was stopped, how private AWS access was preserved, and how to restore the trial if needed.

### Resume on the Fedora controller

- Keep `lab.local/bridge-check/` private. It contains the gateway management identity, five-node inventory, `capacity-timed/`, the issued `capacity-kubeconfig`, and the local probe and packet-capture logs.
- Use `virsh -c qemu:///system net-info hybrid-talos-verify-lan` to find the bridge and `virsh domiflist <guest>` to find the tap devices. Capture only those taps with `dumpcap` and use `tshark` to verify the packets on both sides.
- Start from the issued kubeconfig and the saved `capacity-run.log`. Etcd bootstrap for these disks has already run. Check membership and VIP readiness, then check the Cilium rollout. Run the cross-node probe after both workers are Ready.
- Measure actual host consumption with `df -h /var/lib/libvirt/images` and each guest's allocation with `virsh domblkinfo <guest> vda`. A QCOW2 virtual capacity is an upper limit, while allocation measures current host disk use.

```bash
export PATH="$PWD/lab.local/resume-tools:$PATH"
trial="$PWD/lab.local/bridge-check"
cfg="$trial/capacity-kubeconfig"
context=$(kubectl --kubeconfig "$cfg" config current-context)
talosctl --talosconfig "$trial/capacity-timed/talosconfig" \
  --endpoints 10.10.0.31 --nodes 10.10.0.31 etcd members
kubectl --kubeconfig "$cfg" get nodes -o wide
kubectl --kubeconfig "$cfg" -n kube-system rollout status daemonset/cilium --timeout=5m
kubectl --kubeconfig "$cfg" -n kube-system rollout status deployment/hubble-relay --timeout=5m
bash automation/cluster-checks/verify-linux.sh "$cfg" "$context" \
  hybrid-capacity-worker1 hybrid-capacity-worker2
```
