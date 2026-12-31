# Threat model

The trust boundaries are the home hosts, their dedicated VM LANs, two WireGuard links, the hub, cloud IAM, each cluster’s API, AD and private PKI, the Git remote, and the image registry. Treat control-plane credentials, signing material, the directory, backup encryption recipients, and access to cloud billing as high-value assets. Run all exercises with synthetic users, orders, and invoices.

| Risk | Control | Evidence to collect |
|---|---|---|
| Exposure through home or public networking | Outbound spoke initiation; public hub ingress limited to WireGuard; private admin and service endpoints | Approved public rule inventory, private TLS handshake, negative reachability checks from an authorized test machine |
| Compromised spoke or hub | Scope WireGuard peer routes, filter transit by source and port, keep applications behind TLS, use per-cluster credentials and least-privilege IAM | Allowed invoice call succeeds, unauthorized connection to API or SMB from the other site fails |
| Stolen identity or AD outage | Read-only LDAP bind, explicit RBAC groups and OIDC audience, separately guarded local administrator access, operator audit | Denied access from a low-privilege role; independent admin paths work during disconnection |
| Malicious or accidental Git change or untrusted image | Two-person review, restricted Argo CD projects, signed image digests checked by Kyverno, short-lived registry credentials | Unsigned workload rejected and known-good Git revision restored |
| Workload lateral movement | Default-deny policies with explicit DNS and egress, Pod Security Standards, narrowly scoped Windows HostProcess exception for system components | Positive and negative pod-to-pod probes on Linux and Windows; separate verification for host traffic |
| Linux or Windows runtime anomaly | Tetragon on compatible Linux nodes, Windows Event Logs and Sysmon on Windows | Sample event from each platform, with private fields redacted |
| Cloud state, telemetry, or backups disclose secrets | Separate S3 identities and access scopes by component and backup job, block public access, redact telemetry at source, keep offline recovery material | Policy review, cross-bucket access denial, sample restore without exposing plaintext |
| Accidental denial of service or runaway cloud cost | Bound label cardinality, ingestion and queued disk, and rate-limit replay; reserve billing margin | Disk-pressure and replay drills; cost ledger and resource teardown check |

Remaining risks include a shared hub failure affecting cross-site access, telemetry and new OIDC sign-ins, home upload or power loss, a single DC and single Windows worker, and storage exhaustion on the Linux host. Three Linux control-plane guests share one physical host. Record downtime and recovery from a physical host failure separately from an etcd member failure.
