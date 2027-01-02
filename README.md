# Hybrid Kubernetes Lab

A multi-site Kubernetes and platform-operations lab spanning a Linux KVM host, a Windows VMware host, and an AWS cloud hub. Two home sites connect through a WireGuard hub without inbound port forwarding, while three separate Kubernetes clusters exercise different operating models, from Talos and Cilium to a mixed Linux/Windows kubeadm cluster and a single-server k3s hub.

This is not a single-cluster tutorial. The lab covers the operational work around Kubernetes: routed private networking, mixed-OS workloads, Active Directory and PKI integration, GitOps, observability, SLOs, security controls, backup and disaster recovery, chaos exercises, and a measured rebuild of the Linux cluster.

## Lab overview

| Site | Runtime | Kubernetes | Workloads and services |
|---|---|---|---|
| Linux lab | Fedora host with KVM/libvirt | Talos Linux, three control planes and two workers, Cilium and Hubble, Gateway API | Shop frontend, orders API, per-site telemetry |
| Windows lab | Windows host with VMware Workstation Pro | kubeadm Linux control plane and Linux worker plus a Windows Server worker, Calico VXLAN | AD DS, DNS, AD CS, gMSA invoice service, SMB invoice store, admin workstation |
| AWS hub | Ubuntu Lightsail VM with a public IPv4 address | Single-server k3s with embedded etcd | Mimir, Loki, Tempo, Grafana, Alertmanager, Keycloak with PostgreSQL, S3 object storage |

The lab is designed for two operators working as Linux and Windows leads. Each lead owns one site, both operate the AWS hub, and each reviews the other's validation evidence.

## How the sites fit together

- **Private site-to-site networking:** WireGuard uses the `10.200.0.0/24` overlay. Spokes initiate outbound UDP 51820 to the hub; home routers do not expose inbound ports. The Linux and Windows guest LANs remain separate private networks at `10.10.0.0/24` and `10.20.0.0/24`.
- **Explicit cross-site paths:** Applications reach each other through documented private endpoints and firewall rules rather than broad transit access. The Linux orders API calls the Windows invoice service through a TLS endpoint, and the invoice service writes to an SMB member server outside the Kubernetes lifecycle.
- **Identity and trust:** Active Directory owns human groups and domain resources. Keycloak federates read-only over LDAPS and issues OIDC tokens for the clusters, Grafana, and Argo CD. Local break-glass access remains available for recovery drills.
- **Operations and observability:** Each cluster runs its own Argo CD instance so a hub outage does not remove GitOps access at both sites. Metrics, logs, traces, Kubernetes events, audit data, Windows Event Logs, and Sysmon flow to the hub, with an external heartbeat path to detect a hub failure.
- **Recovery and resilience:** Backups, offline recovery material, and application data have separate restore paths. The capstone rebuilds the Linux cluster from Git and verified backups while measuring recovery time and data loss.

See the [network and port plan](docs/00-architecture/network.md), [architecture decisions](docs/00-architecture/README.md), and [ADRs](docs/adr/README.md) for the full design.

## Architecture diagrams

The main topology and order flow are shown below. The full diagram source is in [Architecture diagrams](docs/00-architecture/diagrams.md).

```mermaid
flowchart LR
  git[Git remote]
  dead[External heartbeat receiver]
  s3[(Amazon S3)]
  subgraph L[Linux lab · 10.10.0.0/24]
    la[Argo CD]
    shop[Shop frontend and orders API]
    lg[WireGuard gateway · 10.200.0.2]
    lc[Site telemetry with disk buffer]
  end
  subgraph H[AWS cloud hub]
    wg[WireGuard hub · 10.200.0.1]
    id[Keycloak and PostgreSQL]
    ha[Argo CD]
    obs[Mimir, Loki, Tempo and Grafana]
    alert[Alertmanager]
  end
  subgraph W[Windows lab · 10.20.0.0/24]
    wa[Argo CD]
    wgt[WireGuard gateway · 10.200.0.3]
    win[Invoice proxy and Windows invoice service]
    ad[DC01 · AD DS, DNS and AD CS]
    smb[(SMB invoice share)]
    wc[Site telemetry with disk buffer]
  end
  lg <-->|UDP through home NAT| wg
  wgt <-->|UDP through home NAT| wg
  la -->|pull| git
  ha -->|pull| git
  wa -->|pull| git
  shop -.->|routed HTTPS| win
  win -->|Kerberos and SMB| smb
  id -.->|LDAPS through tunnel| ad
  lc -.->|private HTTPS| obs
  wc -.->|private HTTPS| obs
  obs --> s3
  obs --> alert
  alert --> dead
```

```mermaid
sequenceDiagram
  participant Client as Load generator
  participant Orders as Linux orders API
  participant Proxy as Windows lab HTTPS proxy
  participant Invoice as Windows .NET invoice service
  participant Share as SMB share
  Note over Orders,Invoice: One W3C trace ID across HTTP calls
  Client->>Orders: Submit order with idempotency key
  Orders->>Proxy: Invoice request and trace context
  Proxy->>Invoice: Forward invoice request
  Invoice->>Share: Write synthetic invoice using gMSA
  Share-->>Invoice: Write result
  Invoice-->>Orders: Return result through proxy
  Orders-->>Client: Acknowledge durable order and invoice result
```

## Current status

- **Linux cluster: validated.** The permanent libvirt/Talos deployment runs five Ready nodes with three voting etcd members, Cilium, Hubble Relay, Gateway API CRDs, and cross-worker DNS and ClusterIP HTTP. The permanent gateway path also passes 1380-byte WireGuard probes with 0% loss. See the [permanent Linux cutover](docs/phases/04-clusters/linux-cutover.md) and [Phase 04 validation](docs/phases/04-clusters/validation.md).
- **AWS hub: pilot validated.** The Lightsail k3s pilot passed private WireGuard access, API readiness, embedded etcd snapshot listing, service DNS, and ClusterIP HTTP. See the [AWS k3s pilot](docs/phases/04-clusters/aws-pilot.md).
- **Windows site: in progress.** VMware, Active Directory, PKI, and mixed-OS cluster automation and runbooks are drafted. Live Windows/VMware acceptance checks remain open and are marked as **UNVERIFIED** in the validation and version records.
- **Platform phases 05–13: planned.** GitOps, identity and RBAC, observability, the shop workload and tracing, SLOs, security controls, backup and recovery, chaos exercises, and the capstone are the next stages.

The [lab guide and progress tracker](docs/README.md) keeps the phase-by-phase status up to date.

## Roadmap

| Phase | Focus |
|---|---|
| 00 | Inventory, host checks, and architecture decisions |
| 01 | WireGuard routing, private DNS, MTU, and firewall verification |
| 02 | OpenTofu and Ansible infrastructure automation |
| 03 | Active Directory, DNS, PKI, and LDAPS |
| 04 | Talos/Cilium, kubeadm/Calico mixed-OS, and k3s clusters |
| 05–09 | GitOps and secrets, identity and RBAC, observability, shop workload and tracing, SLOs and alerting |
| 10–13 | Security controls, backup and disaster recovery, chaos and game days, capstone |

## Repository layout

```text
automation/   Ansible playbooks and Linux/Windows automation scripts
docs/         Lab guide, architecture, ADRs, phase runbooks, validation records
infra/        OpenTofu roots for libvirt and AWS infrastructure
tests/        Unit tests, namespace WireGuard test, and PowerShell validation
lab.local/    Ignored local state, credentials, captures, and recovery material
```

Private state, generated machine configurations, kubeconfigs, plan files, and credentials are kept out of Git under `lab.local/`.

## Start here

- [Lab guide, architecture diagram, and progress tracker](docs/README.md)
- [Architecture and design decisions](docs/00-architecture/README.md)
- [Network, addresses, and firewall plan](docs/00-architecture/network.md)
- [Capacity, costs, and licensing](docs/00-architecture/capacity.md)
- [Threat model](docs/00-architecture/threat-model.md)
- [Version pins and compatibility steps](docs/versions.md)
- [Linux Phase 04 setup tasks](docs/phases/04-clusters/tasks-A.md)
- [Windows setup and VMware checklist](docs/phases/00-inventory/tasks-B.md)
- [Linux verification commands](docs/phases/04-clusters/verify.md)
- [Phase 04 validation record](docs/phases/04-clusters/validation.md)

## Local validation

Run the repository checks from the root checkout:

```bash
bash tests/validate.sh
```

That command runs the Python unit tests, Ansible and Bash syntax checks, and OpenTofu formatting and validation for both infrastructure roots.

The routed-network integration test creates disposable Linux network namespaces and validates real WireGuard tunnels, forwarding, firewall rules, and DNS:

```bash
sudo /usr/bin/python3 tests/network_namespaces.py
```

Windows PowerShell automation parsing is checked with:

```powershell
./tests/validate-powershell.ps1
```

## Capstone

The capstone rebuilds the Linux cluster after its guest disks are destroyed, using Git, offline recovery keys, and verified backups. The targets are **RTO ≤ 120 minutes** for working shop transactions and cross-site tracing and **RPO ≤ 30 minutes** for acknowledged orders, supported by a synthetic transaction ledger outside the destroyed cluster.

After the rebuild, the lab runs 24 hours of load with a surprise site outage injected during the run. Results are recorded as expected degraded behavior, first detection, recovery time, any duplicate or missing invoice, and telemetry replay evidence, followed by a postmortem linked to the evidence.
