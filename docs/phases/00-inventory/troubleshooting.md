# Troubleshoot phase 00

| Symptom | Check next |
|---|---|
| D: and E: report the same disk number | Use authoritative disk inventory and treat both volumes as one failure domain. Plan an off-host copy. |
| Workstation installer is blocked | Record the build, Windows version, and exact error. Check the [Broadcom installer report](https://community.broadcom.com/vmware-cloud-foundation/discussion/vmware-workstation-pro-26h2-26-5-0-installer-blocked-by-windows-smart-app-control-vminstut64-dll) for the matching symptom. Keep Windows security settings enabled. |
| VMware boots one guest but the second becomes unusable | Check host memory, commit charge, disk pressure, and both guest allocations. Record the measured failure under the existing Windows security settings. |
| Both guests boot and private ping fails | Verify both private adapters use the `lab-phase00` LAN segment, map MAC addresses to the right interfaces, confirm the Linux interface is up, and check whether the guest’s existing firewall blocks the probe. |
| Private ping works but Windows HTTPS fails | Verify adapter 1 is attached to NAT, then inspect the guest’s default route and DNS. The internal adapter should have neither an internet gateway nor a competing default route. |
| A VPN or home network overlaps a planned CIDR | Record the conflicting prefix and choose a replacement jointly before assigning addresses. |
| System libvirt connection fails | Re-run from the Linux lead’s actual terminal with the normal libvirt access it has. If it still fails, inspect the local service and socket access before provisioning. |
