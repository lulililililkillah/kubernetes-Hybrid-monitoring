# Linux lead — Talos and the AWS hub

For the deployed cluster, use the [permanent cutover record](linux-cutover.md) and [live acceptance checks](verify.md#linux-kvm-controller). The steps below are for an initial installation.

## Boot Talos into maintenance mode

On the **physical Linux controller** as the **Linux lead**, start from the repository root. Finish the Phase 02 storage, routing and image checks. Add the pinned Talos ISO to the libvirt variables and apply the reviewed plan. The libvirt stack creates an isolated Layer 2 network. With Talos guests configured, the bridge reserves `10.10.0.254` for host management and offers DHCP only to the known Talos MAC addresses. The node configs switch to static addresses with the Ubuntu gateway at `10.10.0.1` after installation.

```bash
umask 077
tofu -chdir=infra/libvirt output -state="$PWD/lab.local/libvirt.tfstate" -json talos_nodes > lab.local/talos-nodes.json
tofu -chdir=infra/libvirt output -state="$PWD/lab.local/libvirt.tfstate" -raw lan_network
jq -r '.[].name' lab.local/talos-nodes.json
```

Start the five named VM definitions after verifying their disks and the 160 GiB free-space gate. The VM names are printed by the previous command.

```bash
jq -r '.[].name' lab.local/talos-nodes.json |
  while IFS= read -r domain; do
    virsh -c qemu:///system start "$domain" || exit 1
  done
virsh -c qemu:///system net-dhcp-leases hybrid-lab-lan
talosctl --nodes 10.10.0.11 version --insecure --short
```

Expect the maintenance API to answer on its assigned address. Confirm that the Talos LAN is private and that packets can pass between Talos guests and the Ubuntu gateway. If they cannot, investigate [the bridge check](troubleshooting.md) before retrying installation. Verify the macOS/Windows hosts do not already route the planned range before changing network definitions.

## Render and apply the machine configs

1. Install the checksum-verified `talosctl`, Helm, and Kubernetes CLI versions from [versions.md](../../versions.md). Use the Linux controller account. If `lab.local/talos-secrets.yaml` exists, keep it and verify its encrypted off-host backup. A new secrets bundle creates a different cluster identity.

   ```bash
   umask 077
   test -f lab.local/talos-secrets.yaml || talosctl gen secrets --output-file lab.local/talos-secrets.yaml
   python3 automation/talos/render.py --nodes lab.local/talos-nodes.json \
     --secrets lab.local/talos-secrets.yaml --output lab.local/talos-machines
   ```

   Expect five configs to pass strict metal-mode validation. The control planes share API VIP `10.10.0.10`. The script renders a disposable single-node profile only when explicitly requested.
2. Review the node names, reserved IPs and the `/dev/vda` target disk before applying configs. Use `--insecure` only for the confirmed maintenance endpoints on the isolated LAN.

   ```bash
   jq -r '.[] | [.address, .name] | @tsv' lab.local/talos-nodes.json |
     while IFS=$'\t' read -r address domain; do
       talosctl apply-config --insecure --nodes "$address" --file "lab.local/talos-machines/$domain.yaml" || exit 1
     done
   ```

3. Wait for the first control plane to reboot from disk and answer over the authenticated Talos API. Inspect its status and logs. When the logs say etcd is waiting to join and invite you to bootstrap the first node, run bootstrap **once** against `10.10.0.11`. The machine can still report `booting` with etcd `Preparing` at that point. Use the first node's address for Talos administration before the VIP is active. [Talos bootstrap procedure](https://docs.siderolabs.com/talos/v1.13/getting-started/getting-started)

   ```bash
   talosctl --talosconfig lab.local/talos-machines/talosconfig --endpoints 10.10.0.11 --nodes 10.10.0.11 get machinestatus
   talosctl --talosconfig lab.local/talos-machines/talosconfig --endpoints 10.10.0.11 --nodes 10.10.0.11 logs machined --tail 100
   ```

   At the bootstrap prompt, initialize the first etcd member and save the Kubernetes client config.

   ```bash
   talosctl --talosconfig lab.local/talos-machines/talosconfig --endpoints 10.10.0.11 --nodes 10.10.0.11 bootstrap
   talosctl --talosconfig lab.local/talos-machines/talosconfig --endpoints 10.10.0.11 --nodes 10.10.0.11 kubeconfig lab.local/talos-kubeconfig --merge=false
   chmod 600 lab.local/talos-kubeconfig
   ```

4. When the API VIP returns success from `kubectl --kubeconfig lab.local/talos-kubeconfig get --raw=/readyz`, install Cilium and the Gateway API CRDs. The Linux node conditions may remain NotReady while the CNI is absent.

   ```bash
   context=$(kubectl --kubeconfig lab.local/talos-kubeconfig config current-context)
   bash automation/talos/install-cilium.sh lab.local/talos-kubeconfig "$context"
   bash automation/cluster-checks/verify-linux.sh lab.local/talos-kubeconfig "$context"
   ```

   For a disposable cluster rendered with `render.py --single-node`, also pass `--single-node` to `install-cilium.sh`. Cilium's default two operator replicas require two distinct nodes. The installer downloads the Gateway API manifest and Cilium chart to a temporary directory and verifies both SHA-256 checksums before applying them.

[Sidero libvirt installation](https://docs.siderolabs.com/talos/v1.13/platform-specific-installations/virtualized-platforms/vagrant-libvirt) · [Cilium values for Talos](https://docs.cilium.io/en/stable/installation/k8s-install-talos-linux/) · [Gateway API release](https://github.com/kubernetes-sigs/gateway-api/releases/tag/v1.6.3)

## Install the k3s hub

From the **Linux controller**, as the **Linux lead**, use the private SSH route to the Ubuntu hub and ensure `wg0` has `10.200.0.1`. Create `lab.local/k3s-inventory.yml` with the host alias defined in the [WireGuard tasks](../01-wireguard-network/tasks-A.md):

```yaml
all:
  children:
    k3s_hub:
      hosts:
        hub:
          ansible_host: hybrid-lab-hub
          ansible_user: ubuntu
          lab_k3s_hub: true
```

```bash
ansible-playbook -i lab.local/k3s-inventory.yml automation/k3s/install.yml
```

The playbook verifies the pinned binary and installer checksum, starts a k3s server with embedded etcd, and checks the API. Run k3s commands through the private SSH alias on the hub. The public cloud firewall continues to expose only WireGuard after bootstrap SSH is removed. A location for the private application ingress is configured in the observability phase. [K3s configuration](https://docs.k3s.io/installation/configuration) · [Embedded etcd](https://docs.k3s.io/installation/ha-embedded/)
