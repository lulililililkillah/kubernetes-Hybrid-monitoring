# Hybrid Kubernetes lab

I’m building three clusters with my friend to practice designing, operating, breaking, and recovering a distributed platform. I lead the Linux lab and my friend leads the Windows lab. We share the AWS hub and verify each other’s work.

- [Architecture and review decisions](00-architecture/README.md)
- [Network, addresses, and firewall](00-architecture/network.md)
- [Capacity, cloud costs, and licensing](00-architecture/capacity.md)
- [Threat model](00-architecture/threat-model.md)
- [Diagrams](00-architecture/diagrams.md)
- [Version pins and verification gates](versions.md)
- [Decision records](adr/README.md)

## Architecture diagram

<img width="1201" height="845" alt="image" src="https://github.com/user-attachments/assets/c4b4119e-93f5-4711-9703-59bb09e66f2c" />


This is our reference sketch. The [architecture review](00-architecture/README.md) records the deployment decisions, including the Windows Home hypervisor, the initial two Linux workers, and Calico VXLAN. The alert path uses Alertmanager and runbook links.

## Start here

- [Windows lead’s first tasks](phases/00-inventory/tasks-B.md) start on the physical Windows host with a copy-paste PowerShell inventory.
- [Linux lead’s first tasks](phases/00-inventory/tasks-A.md) start with libvirt storage, routes, and the AWS estimate.

## How we work

1. Read the phase goals and agree on the integration test. Each of us makes our own design choices before opening any hints.
2. Work in parallel where possible. Use the hints in order and keep solutions closed until both of us have attempted the exercise. Use the plumbing instructions directly.
3. At integration, each of us runs the other’s verification steps from the stated machine and account. Record expected and actual behavior, timings, recovery evidence, and any deviations. Use synthetic data and redact operational credentials and tokens.
4. Commit source, configuration, and sanitized evidence. Track design changes in a decision record. After phase 09, swap drivers for phase 11. My friend drives the Linux restore and I drive the Windows restore under their review.
5. During incidents, the breaker reads the injection steps and the responder reads the symptoms. The breaker records the injection time and keeps the solution closed until the debrief.

## Progress

| Phase | Work | Status |
|---|---|---|
| 00 | [Inventory and architecture decisions](phases/00-inventory/README.md) | First tasks ready for joint review |
| 01 | WireGuard network | Planned |
| 02 | Infrastructure as code | Planned |
| 03 | Active Directory and PKI | Planned |
| 04 | Three Kubernetes clusters | Planned |
| 05 | GitOps and secrets | Planned |
| 06 | Identity and RBAC | Planned |
| 07 | Observability | Planned |
| 08 | Shop workload and distributed tracing | Planned |
| 09 | SLOs and alerting | Planned |
| 10 | Security controls | Planned |
| 11 | Backup and disaster recovery | Planned |
| 12 | Chaos and game days | Planned |
| 13 | Capstone | Planned |

We’ll review the architecture and phase 00 tasks together before writing more phases. We’ll review each subsequent batch of two or three phases. Runbooks, game days, journal templates, and the glossary follow in later batches. We’ll audit the finished tree for broken links, inconsistent addresses or versions, and missing command-based acceptance tests.

## Capstone

Rebuild the Linux cluster after destroying its guest disks, using Git, offline recovery keys, and verified backups. Start the clock when the breaker declares the destruction. Proposed targets are **RTO ≤ 120 minutes** for working shop transactions and cross-site tracing, and **RPO ≤ 30 minutes** for acknowledged orders, supported by evidence from a synthetic transaction ledger outside the destroyed cluster. Git stores desired state. Application data, cluster state, and credentials needed for recovery each have their own restore path.

Run 24 hours of load after the restore. One of us injects a surprise site outage during the run. Record the expected degraded service, first detection, recovery, any duplicate or missing invoice, and telemetry replay evidence. Write a postmortem and link the evidence for both recovery objectives. Treat intentional hub shutdowns during earlier build sessions separately from this continuous test.
