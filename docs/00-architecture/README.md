# Architecture

| Location | Platform | Workloads |
|---|---|---|
| Linux lab | KVM/libvirt, three Talos control planes and two workers initially, Cilium and Hubble | Shop frontend and orders API, ingress using Gateway API, per-site telemetry |
| Windows lab | Local guest network, DC01, a member file server, an admin workstation, a single kubeadm Linux control plane, one Linux worker and one Windows Server worker | AD DS, DNS, AD CS, invoice service with gMSA, synthetic invoices over SMB, per-site telemetry |
| AWS cloud hub | One public-IPv4 Linux VM, WireGuard, single-server k3s | Mimir, Loki, Tempo, Grafana, Alertmanager, Keycloak with PostgreSQL, and managed S3 object storage |

I’ll route only the lab host subnets and expose cross-site applications as explicit private endpoints. The Linux orders API will call the invoice service using a TLS endpoint on the Windows Linux worker. The invoice service writes to an SMB share on a separate domain-joined member VM, on its own data disk and outside the Kubernetes lifecycle. Scope the Windows share and NTFS rights to the invoice gMSA. Allow invoice SMB access only from the verified Windows worker or pod egress source. Keep sensitive components off the public internet.

Run Argo CD locally on each cluster so a hub failure does not eliminate GitOps access at both sites. Each instance pulls from the Git remote using an individual read-only credential. Provision networks and machines with OpenTofu where the provider is suitable, and converge supported guests with Ansible. Use supported Windows hypervisor tooling for VM lifecycle and configure Windows guests with Ansible over authenticated WinRM HTTPS. Talos machine configuration and initial Kubernetes access are part of the platform bootstrap.

AD owns human groups. Keycloak federates read-only over LDAPS and issues OIDC tokens to each Kubernetes API, Grafana, and Argo CD. The kubectl login flow and issuer discovery endpoint must work from each API server as well as from the users’ admin machines. Configure explicit issuer and group prefixes and map named AD groups to least-privilege roles. Local, vaulted break-glass access stays available for each cluster, each local Argo CD instance, Grafana, and the hypervisors. Exercise it with both AD and WireGuard down. On the AWS hub, rehearse the account-level recovery path from a separate admin device using a temporary source-scoped SSH rule and a pre-provisioned emergency credential. Verify the ability to remove the rule after use. Existing tokens can have a limited lifetime during identity outages. Use that behavior in the drill rather than assuming immediate revocation.

Collect metrics, logs, traces, Kubernetes Events and audit logs, and Windows Event Logs and Sysmon. Carry W3C trace context through the shop and Windows service. Include a controlled load generator and use an outside heartbeat receiver to detect failures of the hub and its alert delivery path. Start with a proposed shop SLO of 99.5% successful end-to-end synthetic orders over 30 days of declared service windows. Count an order as good only after its durable acknowledgment and confirmed invoice result. Measure a separate 95% under two seconds objective at the initial test load. Include surprise outages in the window. Use shorter burn-rate observation windows to exercise the rules in the 24-hour capstone. Tie every alert to a runbook. See the [telemetry ADR](../adr/006-telemetry.md) and [resilience ADR](../adr/007-recovery.md) for the operating guarantees.

## Decisions to review together

- Keep Windows Home and test Oracle VirtualBox first. If it fails the VM performance or network gate, approve a supported Windows edition for Hyper-V or use another Windows VM host. See [Windows virtualization](../adr/001-windows-virtualization.md).
- Approve AWS session-based operation within the $70 project budget. See [Cloud hub](../adr/002-cloud-hub.md).
- Confirm the proposed addresses against both home networks, VPNs, and current virtual networks. See the [address plan](network.md).
- Confirm the member file server can run alongside both Windows Kubernetes workers, and validate disk space and a durable order store before the capstone.
