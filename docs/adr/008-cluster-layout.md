# 008 — Cluster layout and Windows networking

## Context

Three clusters exercise distinct operating models. The Windows site’s single Linux worker makes Calico high availability and control-component placement deliberate design choices.

## Options

Use Calico BGP or VXLAN; add Linux workers for HA; or accept a one-worker site and rehearse recovery.

## Choice

Use Cilium VXLAN, Hubble and Gateway API on the KVM cluster. Qualify kube-proxy replacement for the gateway, then test Cilium LoadBalancer IP allocation and L2 announcement for 10.10.0.30 on the Linux VM LAN. Keep the Windows cluster as a kubeadm Linux control plane, Linux worker, and Windows Server 2025 worker. Use Calico VXLAN and the documented HostProcess operator installation. Use its tested Kubernetes minor and scope Typha placement to lab capacity. Validate operator readiness and Windows kube-proxy, DNS, network policies and gMSA end to end before locking the exact manifests. Use domain-joined Windows workers and authorize only the worker computer group to retrieve the invoice gMSA. Bind permission to use its credential specification to the invoice Kubernetes service account. Configure the container process to use a documented identity such as Network Service so its outbound SMB connection uses the gMSA. [Microsoft gMSA container configuration](https://learn.microsoft.com/en-us/virtualization/windowscontainers/manage-containers/gmsa-run-container)

## Consequences

Three Talos control planes tolerate a member outage but share one physical failure domain. Windows has a single control plane and single Windows worker. A Windows upgrade must coordinate Kubernetes support, the base image OS build, and containerd before moving workloads. Retain the Linux worker for Calico’s Linux-only components and treat the single-worker operator topology as **UNVERIFIED** until tested. If it cannot converge, revise placement or add another Linux worker after measuring RAM. [Calico Windows requirements](https://docs.tigera.io/calico/latest/getting-started/kubernetes/windows-calico/requirements) · [Windows Kubernetes support](https://kubernetes.io/docs/concepts/windows/intro/) · [Kubernetes gMSA setup](https://kubernetes.io/docs/tasks/configure-pod-container/configure-gmsa/) · [Windows container version compatibility](https://learn.microsoft.com/en-us/virtualization/windowscontainers/deploy-containers/version-compatibility)
