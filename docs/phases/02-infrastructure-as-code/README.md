# Phase 02 — Provision the lab infrastructure

## Goal and production relevance

Define reproducible infrastructure for the Linux site and cloud hub, then document the VMware guest layout and automate its checks. State, operating system media, and credentials have separate recovery paths. A reviewed plan makes it possible to distinguish an intended VM rebuild from a change that destroys valuable state.

## Bootstrap order

Phase 01 needs three router endpoints. Provision the Linux Ubuntu gateway, the approved AWS hub, and the Windows Ubuntu gateway first using this phase's instructions. Complete Phase 01 routing checks before adding the permanent compute nodes. The gateway-only OpenTofu plan leaves the Talos ISO unset.

## Prerequisites and time

Complete the Phase 00 inventory review, identify a pool with enough real free space, and approve an AWS region and cost estimate before applying the AWS plan. Allow 5–7 hours elapsed, with 3–5 hours for the Linux lead and 2–4 hours for the Windows lead.

## Split and integration

- The [Linux lead](tasks-A.md) prepares the controller, provisions the libvirt stack, and owns the Lightsail plan and cost check.
- The [Windows lead](tasks-B.md) provisions the VMware gateway and prepares the guest disk and network layout.
- Both leads review plan scope, manifests, and IP assignments together. Each reviews the other lead's live evidence and reruns the [verification commands](verify.md) where access permits.

## Acceptance and deliverables

The repository checks must pass. Apply a gateway-only plan to the selected libvirt pool, verify SSH and boot state, and run a second plan with zero changes. Review the Lightsail plan and verify the live instance and restricted ingress when credentials are available. Confirm no private keys, state files, or plan files are tracked. Commit the locked provider selections, the reviewable configuration, and sanitized evidence. The [validation record](validation.md) distinguishes executed tests from pending integration checks.

## Rollback

For a disposable libvirt stack, run `tofu plan -destroy` with its specific variable and state paths. Review every deletion and apply the saved destroy plan only for that disposable stack. The same workflow can delete the Lightsail instance, so first export any persistent state and verify no existing lab service depends on it. Store backups and snapshots independently. Shut down VMware guests from their consoles before removing disposable VM files. Preserve permanent disks until recovery artifacts have been verified.

## Stretch challenges

- Prove the VM definitions are reconstructible from a clean checkout and offline public inputs by recreating the disposable gateway with a distinct name and MAC group.
- Document what the provider replacement plan would do if the cloud bundle, LAN name, or storage pool changed. Compare the predicted behavior with a disposable-only test.
