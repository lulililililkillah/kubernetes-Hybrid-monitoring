# Capacity and licensing

## Inventory

| Host | CPU | RAM | Storage |
|---|---|---|---|
| Linux host | Intel i7-8650U, 4 cores / 8 threads | 31 GiB usable, 23 GiB available when checked | 76 GiB free on the filesystem containing the default libvirt image directory |
| Windows host | Intel i7-12650H, 10 cores / 16 threads | 31.7 GiB | C: 11.3 GiB free, D: 507.2 GiB, E: 611.3 GiB |
| AWS hub | Start with Lightsail Linux x86-64; check selected blueprint and bundle | Choose after the capacity test below | Root SSD for k3s and local working state; S3 for objects and backups |

The Linux host reported Fedora Workstation 43. KVM operation is confirmed by the Linux lead. Phase 00 verifies the active libvirt storage pool. The Windows host reported Windows 11 Home Single Language, build 26300, and an active hypervisor. Phase 00 uses `D:\Lab\VMs` for VMware guest files and `D:\Lab\ISO` for install media, subject to the disk check. E: can serve as independent local staging if it is a separate physical disk. Off-host backups are required either way. Confirm drive type, physical disk layout and filesystem before provisioning. Keep large images and VM files off C:.

## VM memory by tier

All figures are GiB per VM unless a count is given. The two physical hosts fit the comfortable RAM allocations on paper. That estimate needs a concurrent boot and load test. For sustained work on the Windows host, shut down the optional 6 GiB admin guest once its tasks are complete, leaving 22 GiB assigned to other guests.

| VM | Minimum | Comfortable | Full |
|---|---:|---:|---:|
| Linux WireGuard gateway | 1 | 1 | 2 |
| Linux Talos control planes, three | 2 each | 3 each | 4 each |
| Linux Talos workers | 2 × 2 | 2 × 4 | 3 × 6 |
| **Linux guest total / physical target** | **11 / 16** | **18 / 32** | **32 / 48** |
| Windows site WireGuard gateway | 1 | 1 | 2 |
| DC01 | 3 | 4 | 6 |
| Windows SMB member server | 3 | 3 | 4 |
| Windows 11 admin guest | — | 6 | 8 |
| Windows lab Linux control plane | 2 | 3 | 4 |
| Windows lab Linux worker | 2 | 3 | 6 |
| Windows Server worker | 6 | 8 | 12 |
| **Windows guest total / physical target** | **17 / 24** | **28 / 32** | **42 / 64** |
| **Cloud hub** | **8 GB trial** | **8 GB if proven, 16 GB fallback** | **16 GB / 4 vCPU trial** |

- **Minimum** drops the admin guest and third Linux worker, shortens retention, and schedules heavy exercises apart. If steady-state admission, ingestion and identity do not fit together, this tier cannot pass the full capstone.
- **Comfortable** drops the third Linux worker. Keep the admin guest, all three control planes and both workers at each home site and the single hub node. Keep day-to-day load and retention bounded.
- **Full** keeps the third worker, increases per-guest resources and raises memory reserved for replay and sustained load. Both home hosts need more physical RAM or another host to run these allocations.

Linux disk is the first local constraint. Plan about 24 GiB logical per control plane, 32 GiB per worker, 8 GiB for the gateway, and room for installation media, images, repair and backup staging. Target **160 GiB of genuinely free space** on the chosen pool before building the comfortable tier. Resolve that with a separate disk or reclaimed space, or qualify a thinner layout with measured high-water marks. Thin provisioning alone does not add physical capacity. Begin with 2 vCPU per control plane and 2 per worker and measure simultaneous image unpack, policy load and API latency on the four-core host.

On Windows, exercise concurrent Windows image extraction, gMSA and SMB I/O, and VM startup. Use free-space alarms for the host as well as guests. Oversubscribe vCPU conservatively and retest after each OS servicing update. On both home connections, measure upload rate, RTT/loss and replay recovery under a controlled upload. Reserve bandwidth for household traffic and apply a replay limit.

## AWS budget

The plan uses **$70 total** and an **under-$20 target for routine months**. See [the cloud ADR](../adr/002-cloud-hub.md) for the regional quote, alternatives, measured capacity gate, and spending allocations.

## Windows evaluation

Windows Server 2025 evaluation lasts **180 days** and requires internet activation within **10 days** to avoid automatic shutdown. Windows 11 Enterprise evaluation is **90 days**. Start the server clocks when the AD and Windows worker prerequisites are ready, and start the workstation evaluation when the admin workstation is needed. Include the SMB member VM in the Server evaluation schedule. Record installation, activation and expiry dates, rehearse AD recovery before expiration, and plan to rebuild or use valid licensed media for longer work. Keep the workstation disposable. [Windows Server evaluation](https://www.microsoft.com/en-us/evalcenter/evaluate-windows-server-2025) · [Windows 11 Enterprise evaluation](https://www.microsoft.com/en-us/evalcenter/evaluate-windows-11-enterprise)
