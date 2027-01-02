# Phase 01–02 validation record

The [subsequent Linux follow-up](../04-clusters/private-bridge.md) verified private bridge forwarding and reviewed the permanent libvirt plan. The [AWS pilot record](../04-clusters/aws-pilot.md) covers the deployed Lightsail instance and final public ingress.

Executed on **2027-01-01**. The screenshot is a direct capture of the disposable Ubuntu gateway's QEMU console. The network test used five Linux namespaces inside that VM, including two real WireGuard spokes and their hub. The namespace hub and DNS fixture ran locally.

![QEMU console showing the live router services and network namespace test results](../../evidence/phase-02-gateway-validation.png)

| Check | Result |
|---|---|
| OpenTofu 1.13.14 with libvirt 0.9.9 | PASS. A reviewed plan created six disposable libvirt resources. Ubuntu booted and cloud-init completed. The gateway had a NAT DHCP address and `10.10.0.1/24` on its isolated LAN. |
| Repeat OpenTofu plan and teardown | PASS. OpenTofu reported no changes. A reviewed destroy plan then removed only the six disposable resources. |
| Ansible 2.22.1 gateway configuration | PASS. The playbook enabled firewall, WireGuard and DNS on the disposable gateway. A repeat run finished with `changed=0` and `failed=0`. |
| WireGuard and forwarding in Linux namespaces | PASS. A 1380-byte IPv4 ping crossed two spokes. TCP 443 succeeded. TCP 445 timed out across the hub while its local listener answered. |
| DNS integration | PASS. A Linux LAN client resolved a shared lab record and resolved an AD-zone record through the Windows-side DNS fixture. |
| Static validation | PASS. Network unit tests, Ansible syntax checks, and both OpenTofu provider configurations passed. |
| Live AWS Lightsail hub and home WAN paths | UNVERIFIED. The lab AWS profile session had expired. The AWS root was validated locally. |
| Windows VMware host and permanent gateway | UNVERIFIED. The Windows lead must run the documented checks on the physical Windows host. |
| Talos VM plan | PASS. With the checksum-verified Talos 1.13.14 ISO, OpenTofu planned three control planes and two workers, all powered off. The permanent apply remains pending the storage check. |

The physical host reported about 77 GiB available on the filesystem containing the `images` libvirt pool. The documented comfortable-tier target is 160 GiB free. Keep full deployment plans on hold while the storage layout is reviewed.

## Media used for validation

| Image | SHA-256 |
|---|---|
| Ubuntu Noble amd64 cloud image | `8b30889c4dd7210ebb9a875fb57ea0a678064afcbeea2c73fc921352dacf8757` |
| Talos 1.13.14 amd64 metal ISO | `b653295439a63d54b93a0f87ebe719049f1a227b90227ae41226c5f21cbaefbd` |
