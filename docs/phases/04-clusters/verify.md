# Verify Phase 04

## Linux KVM controller

From the repository root on the **physical Linux host** as the **Linux lead**, run:

```bash
lab="$PWD/lab.local/linux-permanent"
config="$lab/kubeconfig"
context=$(kubectl --kubeconfig "$config" config current-context)
kubectl --kubeconfig "$config" get --raw=/readyz
kubectl --kubeconfig "$config" get nodes -o wide
kubectl --kubeconfig "$config" -n kube-system rollout status daemonset/cilium --timeout=5m
kubectl --kubeconfig "$config" -n kube-system rollout status deployment/hubble-relay --timeout=5m
kubectl --kubeconfig "$config" -n kube-system rollout status deployment/coredns --timeout=5m
talosctl --talosconfig "$lab/talos-machines/talosconfig" --endpoints 10.10.0.11 --nodes 10.10.0.11 etcd members
bash automation/cluster-checks/verify-linux.sh "$config" "$context"
```

Expect five Ready nodes, three etcd members, a ready Cilium pod per node and an available Hubble Relay. The service probe checks API health, DNS and Kubernetes ClusterIP HTTP in a disposable namespace. A one-node fixture verifies those behaviors for one VM. It does not establish three-member quorum or Linux host-to-host forwarding.

To verify cross-node forwarding, pass the hostnames of two distinct Ready Linux workers to the same probe, with the server first and the client second. The probe prints each Pod's assigned node after the HTTP check.

```bash
bash automation/cluster-checks/verify-linux.sh "$config" "$context" \
  hybrid-lab-worker1 hybrid-lab-worker2
```

The permanent Talos nodes use Chrony on the gateway at `10.10.0.1` as their NTP source. Keep a protected copy of the private gateway inventory with `lab_lan_serve_ntp: true` so the firewall allows private-subnet UDP 123 to Chrony. The gateway synchronizes from its own upstream independently of the WireGuard tunnel. While the gateway is unavailable, the Talos nodes cannot refresh their time from NTP.

After replacing the gateway, install Chrony and restore its known-good upstream configuration. Add `allow 10.10.0.0/24` to a file under `/etc/chrony/conf.d/` and restart `chrony`. Apply the router playbook with `lab_lan_serve_ntp: true` and verify UDP 123 is allowed on the private LAN. On the gateway, run `chronyc waitsync 12`. On a permanent Talos node, use the pinned client configuration to verify the `TimeStatus` resource reports `SYNCED=true`:

```bash
talosctl --talosconfig "$lab/talos-machines/talosconfig" \
  --endpoints 10.10.0.11 --nodes 10.10.0.11 get timestatus
```

## AWS hub

On the **Ubuntu hub**, connected over its private SSH path as the **hub operator**, run:

```bash
sudo k3s kubectl get --raw=/readyz
sudo k3s kubectl get nodes -o wide
sudo k3s etcd-snapshot --config /dev/null list
```

Expect an OK API, one Ready node and a working etcd snapshot command. The list may be empty before the first snapshot. Check `/etc/rancher/k3s/config.yaml` locally for `cluster-init: true`, pod subnet `10.42.0.0/16`, and service subnet `10.52.0.0/16`. [K3s embedded etcd snapshot CLI](https://docs.k3s.io/cli/etcd-snapshot)

## Mixed Windows and Linux kubeadm cluster

On the **Ubuntu control plane VM**, as the **Windows lead** from the repository root:

```bash
context=$(kubectl --kubeconfig lab.local/windows-kubeconfig config current-context)
kubectl --kubeconfig lab.local/windows-kubeconfig get nodes -o wide
kubectl --kubeconfig lab.local/windows-kubeconfig get tigerastatus
kubectl --kubeconfig lab.local/windows-kubeconfig get nodes -l kubernetes.io/os=windows \
  -o jsonpath='{.items[0].status.nodeInfo.osImage}'
bash automation/cluster-checks/verify-linux.sh lab.local/windows-kubeconfig "$context"
```

Expect the Linux control plane, Linux worker and Windows worker to be Ready. In addition to the Linux probe, schedule one Windows Pod using the reviewed Server Core LTSC 2025 digest. The following creates a disposable client explicitly selected to run on the Windows worker:

```bash
kubectl --kubeconfig lab.local/windows-kubeconfig run windows-service-check --restart=Never \
  --image=mcr.microsoft.com/windows/servercore:ltsc2025@sha256:ff9b3cd907a8ad1f2634cb194f9687eee3f78698a08c39abb66e9752876f3a95 \
  --overrides='{"spec":{"nodeSelector":{"kubernetes.io/os":"windows","node.kubernetes.io/windows-build":"10.0.26100"},"automountServiceAccountToken":false}}' \
  --command -- powershell.exe -NoProfile -Command \
  '$ErrorActionPreference="Stop"; Resolve-DnsName kubernetes.default.svc.cluster.local; if (-not (Test-NetConnection kubernetes.default.svc.cluster.local -Port 443 -InformationLevel Quiet)) { exit 1 }'
kubectl --kubeconfig lab.local/windows-kubeconfig wait --for=jsonpath='{.status.phase}'=Succeeded pod/windows-service-check --timeout=8m
kubectl --kubeconfig lab.local/windows-kubeconfig logs windows-service-check
kubectl --kubeconfig lab.local/windows-kubeconfig delete pod windows-service-check
```

The disposable Pod must resolve the Kubernetes service and connect to port 443. The image index resolves to a Windows Server 2025 build; check the exact guest build and the vendor compatibility matrix before treating an image error as a network problem. [Windows container version compatibility](https://learn.microsoft.com/en-us/virtualization/windowscontainers/deploy-containers/version-compatibility)
