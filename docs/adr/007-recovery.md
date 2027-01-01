# 007 — Backups and recovery targets

## Context

The recovery plan covers a Linux cluster rebuild from Git and backups, application data restore, and independent recovery of AD, Windows data, and hub state.

## Options

Keep VM snapshots only, rely on Git only, or separate recovery by state owner with multiple independent copies.

## Choice

Store signed or integrity-checked off-host backups in scoped S3 storage, with a second encrypted copy of critical restore artifacts outside the lab hosts and their shared hub. Keep recovery credentials and a Git checkout accessible from either site. Take Talos, kubeadm and hub etcd snapshots for control plane state, and use Velero for selected Kubernetes resources and supported Linux volume data. Back up the orders database natively at least every 15 minutes or use continuous archiving, and verify off-host completion and a real restore. Use Windows Server Backup for DC01 system state. Back up AD CS private keys and CA database and the SMB invoice data separately. Include the hub PostgreSQL database, Keycloak configuration and k3s bootstrap token in their recovery plans. [Talos disaster recovery](https://docs.siderolabs.com/talos/v1.13/build-and-extend-talos/cluster-operations-and-maintenance/disaster-recovery) · [K3s etcd snapshots](https://docs.k3s.io/cli/etcd-snapshot) · [Velero documentation](https://velero.io/docs/) · [Microsoft AD forest recovery](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/forest-recovery-guide/ad-forest-recovery-guide)

## Consequences

Proposed Linux RTO is 120 minutes and application RPO is 30 minutes. A successful backup job does not demonstrate either target. Choose one documented primary cluster restore sequence and avoid blindly applying overlapping etcd and Velero restores. In a fresh rebuild, reconcile Git and selectively restore state; rehearse etcd recovery separately and document when to use it. Measure loss against the external ledger and verify idempotency when a retried order finds an invoice written before the outage. Keep AD restore exercises isolated from the live domain until both leads verify the recovery sequence.
