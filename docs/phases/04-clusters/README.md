# Phase 04 — Bring up the three clusters

## Goal and production relevance

Bootstrap Talos with Cilium on KVM, a mixed-OS kubeadm cluster with Calico on VMware, and single-server k3s with embedded etcd on AWS. Verify storage, networking and scheduling independently on each cluster before introducing GitOps, identity or observability dependencies.

## Prerequisites and time

Review [Phase 01 routing](../01-wireguard-network/verify.md), [Phase 02 infrastructure](../02-infrastructure-as-code/verify.md), and [version pins](../../versions.md). The Linux and hub phases can run before Active Directory. Domain join and gMSA on the Windows worker depend on [Phase 03](../03-active-directory-and-pki/README.md). Allow 8–12 hours elapsed, including image pulls and the joint checks. The Windows lead owns the mixed cluster and the Linux lead owns Talos and k3s.

## Split and integration

- The [Linux lead](tasks-A.md) generates Talos configs, bootstraps etcd, installs Cilium and Hubble, then initializes the AWS hub.
- The [Windows lead](tasks-B.md) initializes kubeadm and validates the Linux worker before enrolling the Windows Server worker and enabling HostProcess networking.
- Both leads verify the other cluster's known context and expected CIDRs. Together, check the [acceptance commands](verify.md), run the service probe, and review the remaining gates before moving to GitOps.

## Acceptance and deliverables

Each cluster must expose a private, healthy API, have the planned Ready nodes, and pass service DNS and HTTP checks. The Windows worker must schedule a matching Windows image and reach Kubernetes services. The Linux cluster must run Cilium and Hubble. The hub must use embedded etcd. Record client and server versions, actual node count, evidence and any deferred checks. Commit configurations and sanitized evidence. Keep generated machine configs, kubeconfigs, join tokens and snapshot contents in protected storage.

Run repeatable checks in a visible terminal on the controller. Capture the terminal window with its title bar, the check output, and the final result. Use the original logs or packet files for one-time transitions and label that output as recorded in both the terminal and the caption. Inspect each image at full size for readability and credentials before committing it.

See the [validation record](validation.md) for the observed results, VM console captures, and remaining acceptance checks.

See the [private bridge and capacity follow-up](private-bridge.md) for the Fedora forwarding fix, live packet evidence, and five-node trial.

See the [permanent Linux cutover](linux-cutover.md) for the deployment record, evidence and rollback steps.

See the [AWS pilot record](aws-pilot.md) for the approved bundle, provisioning evidence, and private-access handoff.

## Rollback

For a disposable cluster, stop and remove only the disposable workload and VMs after preserving validation evidence. For a permanent deployment, retain volumes and recover from the previous bootstrap configuration or an approved backup. Cluster-wide reset or deleting etcd data requires a recorded recovery plan and agreement by both leads. Phase 11 covers state restore.

## Stretch challenges

- Compare API readiness, kubelet readiness and Pod readiness during a CNI rollout.
- Plan a staged Windows image baseline change and verify the container OS build family before a worker is updated.
