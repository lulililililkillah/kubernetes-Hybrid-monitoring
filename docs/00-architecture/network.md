# Network and port plan

## Address assignments

Addresses are proposed until both leads check home routers, VPNs, VM networks, and the selected AWS VPC. Keep the home uplink networks distinct from the dedicated VM LANs. The design assumes IPv4 for lab traffic.

| Network or endpoint | Address |
|---|---|
| WireGuard | 10.200.0.0/24 |
| Hub / Linux gateway / Windows gateway WireGuard | 10.200.0.1 / 10.200.0.2 / 10.200.0.3 |
| Linux VM LAN / gateway | 10.10.0.0/24 / 10.10.0.1 |
| Linux Kubernetes API VIP / control planes | 10.10.0.10 / 10.10.0.11–13 |
| Linux workers / shop gateway | 10.10.0.21–23 / 10.10.0.30 |
| Linux Kubernetes pods / services | 10.40.0.0/16 / 10.50.0.0/16 |
| Windows VM LAN / gateway | 10.20.0.0/24 / 10.20.0.1 |
| DC01 / admin workstation / SMB member server | 10.20.0.10 / 10.20.0.11 / 10.20.0.12 |
| Windows lab Linux control plane / Linux worker / Windows worker | 10.20.0.20 / 10.20.0.21 / 10.20.0.22 |
| Private invoice TLS proxy | 10.20.0.21:443 |
| Disposable Windows lab guest network checks | 10.20.0.253–254, reserved for phase 00 |
| Windows Kubernetes pods / services | 10.41.0.0/16 / 10.51.0.0/16 |
| Hub k3s pods / services | 10.42.0.0/16 / 10.52.0.0/16 |

Suggested private DNS namespaces are `lab.test` for shared records and `ad.lab.test` for the domain. Use `oidc.lab.test` and `telemetry.lab.test` at 10.200.0.1, `shop.lab.test` at 10.10.0.30, `invoice.lab.test` at 10.20.0.21, `dc01.ad.lab.test` at 10.20.0.10, and `files.ad.lab.test` at 10.20.0.12. Use the member server’s registered name for Kerberos SMB.

## Routing, MTU, time, and DNS

- Give each site gateway an isolated VM LAN interface and a separate NAT uplink. Use the gateway’s LAN address as the guest default route. Translate ordinary internet egress on the uplink. Preserve site LAN source addresses across WireGuard and measure any separate CNI source NAT at the workload boundary.
- On the hub, associate 10.200.0.2/32 and 10.10.0.0/24 with the Linux peer, and 10.200.0.3/32 and 10.20.0.0/24 with the Windows peer. Each spoke permits the hub overlay IP, the other spoke overlay IP, and the remote VM LAN through its hub peer. Leave home networks, default routes, pod ranges, and ClusterIPs out of WireGuard routes. Enable forwarding where needed and enforce a default-deny transit policy on the gateways and hub. Spokes initiate outbound UDP and use a 25-second persistent keepalive. [WireGuard quick start](https://www.wireguard.com/quickstart/)
- Start the WireGuard interfaces at MTU 1380 and validate in both directions using packet-size probes and a large TLS request. Reserve room for any additional CNI encapsulation on the path where it occurs. Permit necessary ICMP, including IPv4 fragmentation-needed messages. Test each path before fixing pod MTUs. Scope any TCP MSS clamp to a measured path failure.
- Serve `lab.test` from locally available resolver copies and conditionally forward `ad.lab.test` to DC01. DC01 is authoritative for the AD zone and forwards non-AD queries to its local resolver. Put the explicit AD conditional rule above the shared parent zone on lab resolvers. Prevent a loop by handling all other lookups through a separate upstream path. Domain members use DC01 for DNS. Kubernetes DNS forwards these lab zones to the site resolver, and Windows pods use a verified DNS path for AD lookups.
- Keep time independent of the WireGuard tunnel. The permanent Linux nodes use Chrony on the local Ubuntu gateway (`10.10.0.1`), which synchronizes from its own upstream, so a tunnel failure does not cut off time. This is an accepted single-host dependency for the Linux site: if the gateway VM is down, the Linux guests have no NTP source until it is restored. The AWS hub uses its own independent upstream. Give the AD PDC emulator an external time source and let domain members follow the domain time hierarchy. Use UTC for incident evidence. [Windows Time service](https://learn.microsoft.com/en-us/windows-server/networking/windows-time-service/windows-time-service-top)

## Firewall intent

Rules are stateful. Traffic not listed here requires a documented addition before implementation. Validate node-to-node rules against the selected CNI and Kubernetes releases before applying them.

| Source → destination | Protocol / port | Purpose |
|---|---|---|
| Spoke NAT uplinks → public hub | UDP 51820 | Normal public ingress |
| Authorized lab admins → lab Kubernetes APIs | TCP 6443 over private paths | Cluster administration and authorized bootstrap |
| Talos admins and control plane nodes → Talos control plane nodes | TCP 50000 | Talos API |
| Talos control plane nodes → Talos workers | TCP 50000 | Talos API |
| Talos workers → Talos control plane nodes | TCP 50001 | Talos worker trust bootstrap |
| API servers → own kubelets | TCP 10250 | Kubernetes node API |
| Linux lab control planes peer-to-peer | TCP 2379–2380, scoped separately by role | etcd client and peer traffic |
| Linux lab nodes → Linux lab nodes | UDP 8472 for selected Cilium VXLAN | CNI tunnel |
| Windows lab nodes → Windows lab nodes | UDP 4789 for Calico VXLAN | CNI tunnel |
| Shop clients → shop gateway; Linux orders egress → invoice proxy | TCP 443 | Shop and invoice traffic |
| Invoice proxy → Windows service | Private service port, planned TCP 8443 with TLS | Invoice upstream |
| Site agents, admins and API servers → hub private ingress | TCP 443 | OTLP over TLS, metrics remote write, UI, OIDC discovery and JWKS |
| Hub Keycloak → DC01 | TCP 636 | Read-only LDAPS |
| Lab guests → approved resolvers | UDP/TCP 53 | DNS including conditional forwarding |
| Time clients → designated time servers | UDP 123 | NTP |
| Windows domain members → DC01 | DNS 53, Kerberos 88 and 464, LDAP/CLDAP 389, TCP 445 and 135 plus scoped dynamic RPC, according to domain operations | Domain join, gMSA, Group Policy and domain operation |
| Verified invoice Windows egress source → SMB member server | TCP 445 inside Windows lab | Invoice data |
| Approved management machine → Windows guests | TCP 5986 | Authenticated WinRM HTTPS |
| Guests or hub → approved external services | TCP 443, plus TCP 80 for signed Ubuntu package repositories as needed | Packages, image registries, Git, S3, heartbeat receiver |

Do a dedicated rule review for AD CA enrollment, certificate revocation endpoints, and any optional global catalog path. Avoid making their ports broadly available between sites. For registry downloads, document any required egress additions. For hub recovery, temporarily allow a known admin source to reach TCP 22 via the cloud firewall and remove the rule after use. Keep k3s internal CNI and etcd services local to the hub. [Kubernetes ports](https://kubernetes.io/docs/reference/networking/ports-and-protocols/) · [Windows service ports](https://learn.microsoft.com/en-us/troubleshoot/windows-server/networking/service-overview-and-network-port-requirements) · [Cilium firewall requirements](https://docs.cilium.io/en/stable/operations/system_requirements/) · [Calico Windows requirements](https://docs.tigera.io/calico/latest/getting-started/kubernetes/windows-calico/requirements) · [Talos network connectivity](https://docs.siderolabs.com/talos/v1.13/learn-more/talos-network-connectivity)
