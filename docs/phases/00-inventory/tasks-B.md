# Windows lead — first tasks

Start here on the physical Windows 11 machine. We already captured the CPU, RAM, edition and initial free space. First confirm where the VM files can live, then prove the host can run the guests and their private network.

## 1. Check storage and routes

On the **physical Windows host**, open **Windows PowerShell as a local administrator** and paste this block. It only reads system information.

```powershell
Get-Volume -DriveLetter C,D,E |
    Select-Object DriveLetter, FileSystem, HealthStatus,
        @{Name='FreeGiB'; Expression={[math]::Round($_.SizeRemaining / 1GB, 1)}} |
    Format-Table -AutoSize

Get-Partition -DriveLetter D,E |
    Select-Object DriveLetter, DiskNumber |
    Format-Table -AutoSize

Get-NetRoute -AddressFamily IPv4 |
    Sort-Object DestinationPrefix, RouteMetric |
    Select-Object DestinationPrefix, InterfaceAlias, NextHop |
    Format-Table -AutoSize
```

Confirm D: is healthy, writable, and still has room for VM disks. If D: and E: have the same disk number, count them as one physical failure domain. Together, check for overlap with every planned subnet, including broader routes such as a VPN’s `10.0.0.0/8`. Share the overlap findings and the D:/E: disk relationship. Keep the full route output local. [Get-Volume](https://learn.microsoft.com/en-us/powershell/module/storage/get-volume) · [Get-Partition](https://learn.microsoft.com/en-us/powershell/module/storage/get-partition) · [Get-NetRoute](https://learn.microsoft.com/en-us/powershell/module/nettcpip/get-netroute)

## 2. Prepare files and boot a Linux test VM

If D: passes, run this on the **physical Windows host** in **Windows PowerShell as a local administrator**. These are the lab paths.

```powershell
New-Item -ItemType Directory -Force -Path 'D:\Lab\ISO', 'D:\Lab\VMs'
```

- Put installation ISOs in `D:\Lab\ISO`. Set the VirtualBox Machine Folder to `D:\Lab\VMs` in the new VM wizard. Follow the [version pins](../../versions.md) for the installer and OS media.
- Install the pinned VirtualBox Windows host package using a local administrator account. Keep host security settings enabled. In VirtualBox Manager, create `lab-test-linux` from the Ubuntu Server ISO, using 2 vCPUs, 2 GiB RAM, and a dynamically allocated 20 GiB virtual disk. Use manual installation and accept the default partitioning **inside this disposable guest**.
- In the powered-off VM’s network settings, configure adapter 1 as **NAT** and adapter 2 as **Internal Network**, named `lab-phase00`. Make sure both adapters are connected. Start Ubuntu from the virtual disk, then power it off cleanly and start it again. Record whether it reaches the login prompt on both attempts. [Oracle VirtualBox manual](https://download.virtualbox.org/virtualbox/7.2.24/UserManual.pdf) · [Ubuntu Server installation](https://ubuntu.com/server/docs/tutorial/basic-installation/)

## 3. Run the joint guest test

Create `lab-test-windows` with 2 vCPUs, 8 GiB RAM, a dynamically allocated 64 GiB virtual disk, and the same two adapter settings. Use an already licensed disposable Windows Server 2025 guest if available. If using evaluation media, agree on the start date with the Linux lead before installing, record the expiry, and complete activation within the vendor’s window. If that timing is still open, complete steps 1 and 2 now and mark the joint guest result **UNVERIFIED**. [Windows Server 2025 Evaluation Center](https://www.microsoft.com/en-us/evalcenter/evaluate-windows-server-2025)

- Boot both guests concurrently and follow the [verification commands](verify.md).
- Record cold boot times, whether both guests stayed usable, and the private connectivity and NAT results. Flag pauses, unexpected shutdowns, or severe host paging. We’ll test Windows container image extraction during Windows node qualification.
- Share a sanitized summary with the Linux lead for a second run. Keep ISO and VM files, full host routing output, keys, and product credentials out of Git. Commit the joint results to `docs/phases/00-inventory/inventory-results.md` once both leads have reviewed them.

Build the permanent gateway and AD VMs in their later phases, after we agree on the test results.
