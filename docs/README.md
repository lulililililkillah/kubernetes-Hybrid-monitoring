# Hybrid Kubernetes lab

This lab covers the design, operation, testing, and recovery of a distributed Kubernetes platform. The Linux lead owns the KVM site. The Windows lead owns the VMware Workstation Pro site and Active Directory. Both leads operate the AWS hub and verify each other’s work.

- [Architecture and review decisions](00-architecture/README.md)
- [Network, addresses, and firewall](00-architecture/network.md)
- [Capacity, cloud costs, and licensing](00-architecture/capacity.md)
- [Threat model](00-architecture/threat-model.md)
- [Diagrams](00-architecture/diagrams.md)
- [Version pins and verification gates](versions.md)
- [Decision records](adr/README.md)

## Architecture diagram

<img width="1304" height="1080" alt="2cd3f00649727494f85b87ff3aa3067b" src="https://github.com/user-attachments/assets/ca65619d-c7fa-4e54-ba49-b71d0eb2b22d" />



The reference sketch predates the VMware Workstation Pro decision. The [current architecture](00-architecture/README.md) lists the deployment choices, including VMware for the Windows host, two initial Linux workers, and Calico VXLAN.

## Start here

- [Windows lead’s first tasks](phases/00-inventory/tasks-B.md) start on the physical Windows host with a copy-paste PowerShell inventory.
- [Linux lead’s first tasks](phases/00-inventory/tasks-A.md) start with libvirt storage, routes, and the AWS estimate.

## Lab workflow

1. Read the phase goals and agree on the integration test. Each lead makes design choices before opening the hints.
2. Work in parallel where possible. Use the hints in order and keep solutions closed until both leads have attempted the exercise. Use the plumbing instructions directly.
3. At integration, each lead runs the other lead’s verification steps from the stated machine and account. Record expected and actual behavior, timings, recovery evidence, and any deviations. Use synthetic data and redact operational credentials and tokens.
4. Commit source, configuration, and sanitized evidence. In the phase's validation record, describe what you changed and why, which commands you ran and from where, what they returned, and the next check to run. Include direct console or terminal captures of relevant milestones and failures. Note which VM and network each capture came from. Track design changes in a decision record. After phase 09, swap drivers for phase 11. The Windows lead drives the Linux restore, and the Linux lead drives the Windows restore. Each reviews the other’s work.
5. During incidents, the breaker reads the injection steps and the responder reads the symptoms. The breaker records the injection time and keeps the solution closed until the debrief.

## Progress

| Phase | Work | Status |
|---|---|---|
| 00 | [Inventory and architecture decisions](phases/00-inventory/README.md) | First tasks ready for joint review |
| 01 | [WireGuard network](phases/01-wireguard-network/README.md) | Ready for joint integration |
| 02 | [Infrastructure as code](phases/02-infrastructure-as-code/README.md) | Ready for joint review |
| 03 | [Active Directory and PKI](phases/03-active-directory-and-pki/README.md) | Automation and runbook drafted. Live DC01 and hub checks pending |
| 04 | [Three Kubernetes clusters](phases/04-clusters/README.md) | [Permanent Linux cluster passed](phases/04-clusters/linux-cutover.md): five Ready Talos nodes, three voting etcd members and cross-worker DNS/HTTP. [AWS k3s pilot passed](phases/04-clusters/aws-pilot.md). Windows VMware cluster and application Gateway API route behavior pending |
| 05 | GitOps and secrets | Planned |
| 06 | Identity and RBAC | Planned |
| 07 | Observability | Planned |
| 08 | Shop workload and distributed tracing | Planned |
| 09 | SLOs and alerting | Planned |
| 10 | Security controls | Planned |
| 11 | Backup and disaster recovery | Planned |
| 12 | Chaos and game days | Planned |
| 13 | Capstone | Planned |

Both leads review the Phase 01–02 automation and validation evidence before starting Phase 03. Later reviews cover two or three phases at a time. Runbooks, game days, journal templates, and the glossary follow in later batches. The final audit checks links, addresses, versions, and command-based acceptance tests.

## Capstone

Rebuild the Linux cluster after destroying its guest disks, using Git, offline recovery keys, and verified backups. Start the clock when the breaker declares the destruction. Proposed targets are **RTO ≤ 120 minutes** for working shop transactions and cross-site tracing, and **RPO ≤ 30 minutes** for acknowledged orders, supported by evidence from a synthetic transaction ledger outside the destroyed cluster. Git stores desired state. Application data, cluster state, and credentials needed for recovery each have their own restore path.

Run 24 hours of load after the restore. The breaker injects a surprise site outage during the run. Record the expected degraded service, first detection, recovery, any duplicate or missing invoice, and telemetry replay evidence. Write a postmortem and link the evidence for both recovery objectives. Treat intentional hub shutdowns during earlier build sessions separately from this continuous test.
