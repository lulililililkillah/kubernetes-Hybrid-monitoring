# 004 — GitOps bootstrap and secret storage

## Context

We need repeatable GitOps for three clusters and a recovery path that works without AD or the hub. Git may contain encrypted secret data and public metadata. Private keys and plaintext credentials live outside Git.

## Options

Use SOPS with age and local bootstrap, or operate Vault with External Secrets and independent unseal, backup, and authentication procedures.

## Choice

Use SOPS with age and a different recipient set for each cluster. Bootstrap each Argo CD instance with a local, read-only repository credential and mount only its own decryption key into a dedicated Config Management Plugin sidecar. Provision the bootstrap material from a locally available encrypted recovery bundle whose recovery key is stored independently. Enable Kubernetes Secret encryption at rest with distribution-specific configuration and test restoring the corresponding encryption keys. [SOPS](https://github.com/getsops/sops) · [Argo CD plugin documentation](https://argo-cd.readthedocs.io/en/stable/operator-manual/config-management-plugins/) · [Kubernetes Secret encryption](https://kubernetes.io/docs/tasks/administer-cluster/encrypt-data/)

## Consequences

Anyone controlling the decrypting process can access the plaintext it needs. Restrict repository access, plugin execution and log output, review Argo CD API and cache exposure, and prohibit secret output from verification evidence. Rehearse recipient rotation and restore into an isolated cluster before relying on the backup. Vault is a stretch exercise if we want to learn lease and unseal operations.
