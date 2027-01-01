# Phase 00 — Inventory and architecture decisions

## Goal and production relevance

Confirm the two hosts can run the proposed layout, identify storage and network conflicts, qualify the Windows virtualization path, and agree on a cloud spending plan. These checks keep hardware constraints and untested assumptions from forcing an infrastructure redesign after the platform holds data.

## Prerequisites and time

Read the [architecture](../../00-architecture/README.md) and [version pins](../../versions.md). Have local admin access on Windows, normal-user libvirt access on Linux, and a planned source for evaluation or licensed Windows media. Allow **3–5 hours elapsed**, about **2 hours for the Linux lead** and **3–4 hours for the Windows lead**, including guest installations and a joint review. Both leads can complete the read-only inventory before the guest test.

## Split and integration

- [Linux lead tasks](tasks-A.md) cover VM storage, the address plan, and the AWS estimate.
- [Windows lead tasks](tasks-B.md) start with a copy-paste storage and route inventory, then qualify VMware Workstation Pro and the guest network.
- Together, compare routed prefixes, watch both Windows-hosted test guests run, and repeat the private connectivity probe. Each lead reviews the other’s evidence and signs off on their capacity and compatibility assumptions.

## Acceptance and deliverables

Run the [acceptance commands](verify.md) and compare their results with the stated expectations. The inventory gate passes when both leaders accept the reviewed address plan, disk layout, Windows guest connectivity, and estimated AWS spend. Record any deferred Windows evaluation as an open gate. Update the [inventory record](inventory-results.md) with summarized results, both reviewers, and any changes to the architecture or ADRs.

## Rollback

Shut down the disposable guests from their consoles. If removing them in Workstation Pro, verify the VM name and full folder under `D:\Lab\VMs` before deleting the test files. The inventory commands leave host networking and storage configuration alone. If VMware Workstation Pro fails the test, discuss the supported alternatives in the [virtualization ADR](../../adr/001-windows-virtualization.md) before provisioning permanent Windows guests.

## Stretch challenges

- Repeat both guest cold boots during ordinary host workload and compare guest readiness times and host memory pressure.
- Evaluate an alternative subnet layout against the route tables and explain how much of the build would change if a home network moved into the lab range.
