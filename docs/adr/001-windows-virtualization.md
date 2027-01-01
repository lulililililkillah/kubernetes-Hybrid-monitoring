# 001 — Windows guest virtualization

## Context

My friend’s host runs Windows 11 Home Single Language. Microsoft excludes Home from the Hyper-V role even when the inventory reports an active hypervisor. Oracle documents potential slowdowns when VirtualBox coexists with the Windows hypervisor. [Microsoft Hyper-V requirements](https://learn.microsoft.com/en-us/windows-server/virtualization/hyper-v/get-started/install-hyper-v) · [Oracle VirtualBox manual](https://download.virtualbox.org/virtualbox/7.2.24/UserManual.pdf)

## Options

Try VirtualBox on the current host, move to a supported Windows edition with Hyper-V, or use another physical virtualization host. A Linux-only compatibility layer would miss the Windows worker and AD recovery exercises.

## Choice

Try VirtualBox on Windows Home with host security features enabled and keep the LAN layout portable. Start with D: as the provisional VM location. Use a PowerShell wrapper around the documented VM tooling for reproducibility and hand off to Ansible once the Windows guests are reachable.

## Consequences

At the phase 00 gate, run one Linux guest and one Windows Server guest together. Verify stable private addressing, VM-to-VM connectivity, and cold starts. The [phase 00 checklist](../phases/00-inventory/tasks-B.md) covers the private guest network and NAT uplink. We qualify gateway routing in phase 01 and Windows container image extraction during node qualification. Mark coexistence on this exact host **UNVERIFIED** until that check passes. If the gate fails, revisit supported Hyper-V or another host before building AD. This draft assumes no Windows upgrade purchase.
