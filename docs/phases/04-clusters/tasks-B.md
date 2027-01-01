# Windows lead — mixed-OS kubeadm cluster

## Prepare the Linux guests

Provision the Linux control plane at `10.20.0.20` and Linux worker at `10.20.0.21` from the [VMware layout](../02-infrastructure-as-code/tasks-B.md#prepare-the-remaining-vm-layout). Host them on `hybrid-lab-windows` and set the private router to `10.20.0.1`. Use the supported Ubuntu guest baseline. On the **Ubuntu lab controller** as the **Windows lead**, activate the controller environment and create `lab.local/kubeadm-inventory.yml`. Use the Ubuntu guest account created during installation. The example uses `labadmin`.

```yaml
all:
  children:
    kubeadm_linux:
      vars:
        ansible_user: labadmin
        lab_kubeadm_node: true
      hosts:
        windows-control-plane:
          ansible_host: 10.20.0.20
        windows-linux-worker:
          ansible_host: 10.20.0.21
```

```bash
ansible-playbook -i lab.local/kubeadm-inventory.yml automation/kubeadm/prepare-linux.yml --ask-become-pass
```

The play prepares containerd with systemd cgroups, disables swap on the two dedicated guests, and pins kubeadm, kubelet and kubectl. Leave the physical Windows host unchanged.

## Initialize kubeadm and Calico

1. On the **Ubuntu control plane** as the **Windows lead's sudo-capable guest account**, work from the repository root. Initialize the cluster once using the checked-in config and copy the local admin kubeconfig to a protected directory.

   ```bash
   sudo kubeadm config validate --config automation/kubeadm/windows-site.yml
   sudo kubeadm init --config automation/kubeadm/windows-site.yml
   mkdir -p lab.local
   sudo install -m 0600 -o "$(id -u)" /etc/kubernetes/admin.conf lab.local/windows-kubeconfig
   context=$(kubectl --kubeconfig lab.local/windows-kubeconfig config current-context)
   bash automation/kubeadm/install-calico.sh lab.local/windows-kubeconfig "$context"
   ```

2. Generate a short-lived join command on the **control plane VM** as the same sudo-capable account with `sudo kubeadm token create --ttl 15m --print-join-command`. On the **Ubuntu worker VM**, run the resulting command with sudo. Keep the token out of Git, transcripts and screenshots. If the operator is waiting for a Linux worker, join the worker, wait for it to register, then rerun the Calico script.
3. On the **control plane VM**, check Calico and the Linux worker. The Windows HNS and HostProcess path depends on a healthy Linux worker. Confirm strict IPAM affinity before joining a Windows node.

   ```bash
   kubectl --kubeconfig lab.local/windows-kubeconfig get nodes -o wide
   kubectl --kubeconfig lab.local/windows-kubeconfig get tigerastatus
   kubectl --kubeconfig lab.local/windows-kubeconfig get ipamconfigurations default -o jsonpath='{.spec.strictAffinity}'
   ```

[Installing kubeadm](https://v1-36.docs.kubernetes.io/docs/setup/production-environment/tools/kubeadm/install-kubeadm/) · [Calico Windows operator installation](https://docs.tigera.io/calico/latest/getting-started/kubernetes/windows-calico/operator)

## Join the Windows Server worker

1. From the **lab-win-worker Windows Server 2025 VM console**, open **Windows PowerShell as local Administrator**. Verify build family `26100` and the private IP `10.20.0.22`. Use the checkout at `C:\Lab\kubernetes-Hybrid-monitoring`. Set the guest name to `lab-win-worker` before preparing the runtime. If Phase 03 is ready, use DC01 for DNS and join the domain with a delegated lab account before the later gMSA exercise.
2. Run the worker setup. If it first enables the Containers feature, restart the guest from the console and run the same script again. The script uses process isolation for the planned Windows container tests.

   ```powershell
   Set-Location 'C:\Lab\kubernetes-Hybrid-monitoring'
   .\automation\windows\Prepare-LabWorker.ps1
   Test-NetConnection -ComputerName '10.20.0.20' -Port 6443
   ```

3. On the **Ubuntu control plane** create a new 15-minute join command. In **Windows PowerShell as the local Administrator inside lab-win-worker**, run the generated arguments using the full exe path. Replace the two example placeholders with the generated values.

   ```powershell
   & 'C:\k\kubeadm.exe' join '10.20.0.20:6443' --token 'TOKEN_FROM_CONTROL_PLANE' --discovery-token-ca-cert-hash 'sha256:HASH_FROM_CONTROL_PLANE'
   ```

4. On the **Ubuntu control plane** as the Windows lead, run the HostProcess kube-proxy installer and verify Windows scheduling.

   ```bash
   context=$(kubectl --kubeconfig lab.local/windows-kubeconfig config current-context)
   bash automation/kubeadm/install-windows-proxy.sh lab.local/windows-kubeconfig "$context"
   kubectl --kubeconfig lab.local/windows-kubeconfig get nodes -l kubernetes.io/os=windows -o wide
   kubectl --kubeconfig lab.local/windows-kubeconfig -n kube-system rollout status daemonset/kube-proxy-windows --timeout=5m
   ```

The Windows runtime and Calico image pulls require the live guest qualification. Inspect the Windows node's HNS, kubelet and containerd logs if it does not become Ready. [Kubernetes Windows worker setup](https://kubernetes.io/docs/tasks/administer-cluster/kubeadm/adding-windows-nodes/) · [Windows container version compatibility](https://learn.microsoft.com/en-us/virtualization/windowscontainers/deploy-containers/version-compatibility)
