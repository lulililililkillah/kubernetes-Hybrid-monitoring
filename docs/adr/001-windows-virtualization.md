# 001 — Windows guest virtualization

## Context

The Windows lab host runs Windows 11 Home Single Language and reports an active Windows hypervisor. The lab needs Windows Server and Linux guests on an isolated LAN with an outbound path. [Windows host edition requirements](https://learn.microsoft.com/en-us/windows-server/virtualization/hyper-v/get-started/install-hyper-v) · [VMware Workstation 26H2 announcement](https://community.broadcom.com/vmware-cloud-foundation/communities/communityhomeblogs?CommunityKey=fb707ac3-9412-4fad-b7af-018f5da56d9f)

## Options

Run VMware Workstation Pro on the current machine, use Hyper-V on a supported Windows edition, or use a separate virtualization host.

## Choice

Use **VMware Workstation Pro 26H2** on the existing Windows host. Store VM files under `D:\Lab\VMs` and media under `D:\Lab\ISO`. Attach both test VMs to the `lab-phase00` LAN segment and give each a NAT adapter. In the permanent layout, the Windows gateway owns the NAT uplink and the lab guests use its private LAN. Phase 02 defines the reproducible VMware build procedure and Ansible guest configuration.

## Consequences

Keep the existing host security settings. Run the [Phase 00 checks](../phases/00-inventory/tasks-B.md) with Ubuntu and Windows Server running concurrently. VMware installation and concurrent guest operation on this exact host are **UNVERIFIED** until the checks pass. If the installer is blocked or the VMs are unstable, capture the version and error before selecting another supported build or host. Phase 01 qualifies gateway routing. Windows node qualification covers container image extraction.
