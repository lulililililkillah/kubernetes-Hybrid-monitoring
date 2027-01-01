# Windows lead — Phase 00 setup

The Windows lead checks the host, creates two test VMs in VMware Workstation Pro, and verifies private networking and outbound internet access. Record each result in the [Phase 00 inventory record](inventory-results.md).

## Paths on the physical Windows host

| Item | Full path |
|---|---|
| VMware Workstation Pro 26H2 installer | `D:\Lab\ISO\VMware-Workstation-Full-26H2-25993741.exe` |
| Ubuntu Server ISO | `D:\Lab\ISO\ubuntu-24.04.5-live-server-amd64.iso` |
| Windows Server 2025 ISO | `D:\Lab\ISO\Windows-Server-2025-x64.iso` |
| Ubuntu test VM | `D:\Lab\VMs\lab-test-linux\lab-test-linux.vmx` |
| Windows Server test VM | `D:\Lab\VMs\lab-test-windows\lab-test-windows.vmx` |

## 1. Check storage and routes

On the **physical Windows host**, open **Start**, search for **Windows PowerShell**, right-click it, and select **Run as administrator**. Paste the block and press **Enter**.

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
    Select-Object DestinationPrefix, InterfaceAlias |
    Format-Table -AutoSize
```

- Confirm D: is **Healthy**, writable, and still has space for the VMs. Compare the D: and E: disk numbers. Matching numbers mean both volumes are on the same disk.
- Compare `DestinationPrefix` with the [planned lab subnets](../../00-architecture/network.md#address-assignments). A route such as `10.0.0.0/8` overlaps the Windows lab’s `10.20.0.0/24`. The default route `0.0.0.0/0` is expected. Record possible conflicts in the inventory record. If D: is unavailable or a route overlaps, resolve the disk or subnet before using the paths and IPs below.

[Windows storage commands](https://learn.microsoft.com/en-us/powershell/module/storage/get-volume) · [Disk numbers](https://learn.microsoft.com/en-us/powershell/module/storage/get-partition) · [IPv4 routes](https://learn.microsoft.com/en-us/powershell/module/nettcpip/get-netroute)

## 2. Prepare the media and install VMware Workstation Pro

1. In the same **administrator PowerShell on the physical host**, create the media and VM folders.

   ```powershell
   New-Item -ItemType Directory -Force -Path 'D:\Lab\ISO', 'D:\Lab\VMs'
   Get-Item -LiteralPath 'D:\Lab\ISO', 'D:\Lab\VMs' | Select-Object FullName
   ```

   The output should show `D:\Lab\ISO` and `D:\Lab\VMs`.
2. Sign in to the [Broadcom VMware Workstation downloads page](https://support.broadcom.com/group/ecx/productdownloads?freeDownloads=true&subfamily=VMware+Workstation+Pro). Select **VMware Workstation Pro 26H2 for Windows**, download build **25993741**, and save the installer as `D:\Lab\ISO\VMware-Workstation-Full-26H2-25993741.exe`. Download the [Ubuntu Server 24.04.5 AMD64 ISO](https://releases.ubuntu.com/24.04/) to the exact path in the table.
3. In File Explorer, open `D:\Lab\ISO` and run the VMware installer. Accept the default installation location. Restart Windows if prompted, open **VMware Workstation Pro** from Start, and check **Help → About VMware Workstation**. Record **26H2 / 26.5.0, build 25993741**. If the installer is blocked, record the exact error and follow the [troubleshooting guide](troubleshooting.md).

[Broadcom 26H2 announcement and release notes](https://community.broadcom.com/vmware-cloud-foundation/communities/communityhomeblogs?CommunityKey=fb707ac3-9412-4fad-b7af-018f5da56d9f) · [Broadcom Windows installation guide](https://community.broadcom.com/vmware-cloud-foundation/blogs/jahnin-rajamoni/2026/12/01/installing-vmware-workstation-pro)

## 3. Create the Ubuntu test VM

### Create the VM and attach the ISO

1. In **VMware Workstation Pro** on the physical host, select **File → New Virtual Machine → Typical**. Select **I will install the operating system later**. Choose **Linux → Ubuntu 64-bit**.
2. Set the name to `lab-test-linux` and the location to `D:\Lab\VMs\lab-test-linux`. Set the maximum disk size to **20 GB** and select **Store virtual disk as a single file**. Finish the wizard.
3. Open **VM → Settings → Hardware**. Set **Memory** to **2048 MB**, and set **Processors** to **1 processor** with **2 cores per processor**. Select **CD/DVD → Use ISO image file**, enter `D:\Lab\ISO\ubuntu-24.04.5-live-server-amd64.iso`, and select **Connect at power on**.

### Configure both adapters while the VM is powered off

Apply the following settings to this VM and the Windows Server VM in step 4.

| Adapter | VMware setting | Use |
|---|---|---|
| First network adapter | **NAT** and **Connect at power on** | Internet access through the physical host |
| Second network adapter | **LAN segment**, `lab-phase00`, and **Connect at power on** | Private link between the two test VMs |

1. In **VM → Settings → Hardware**, select the existing **Network Adapter** and set it to **NAT**.
2. Select **Add → Network Adapter → Finish**. Select the new adapter, open **LAN Segments**, select **Add**, and create `lab-phase00` if it does not already exist. Set the new adapter’s connection to **LAN segment**, select `lab-phase00`, and save the settings.
3. Open **Advanced** for the second adapter and record its **MAC Address** in local notes. If the address is not assigned yet, power on the VM, then check the adapter again. The address identifies the correct guest interface during verification.

[Broadcom virtual machine wizard](https://community.broadcom.com/vmware-cloud-foundation/blogs/jahnin-rajamoni/2026/12/02/creating-a-workstation-virtual-machine-using-existing-vmdk-virtual-disks) · [VMware Workstation documentation](https://techdocs.broadcom.com/us/en/vmware-cis/desktop-hypervisors/workstation-pro.html)

### Install and restart Ubuntu

1. Select **Power on this virtual machine**. In the Ubuntu installer, choose the language and keyboard, then select **Ubuntu Server**. Keep automatic IPv4 on the NAT adapter and leave the LAN segment adapter unconfigured.
2. Select **Use an entire disk** only when the installer shows the single **20 GB** virtual disk. Use `lab-test-linux` as the server name, create a local user, and finish installation with the default optional package selections.
3. Select **Reboot Now**. If the installer asks for the media to be removed, open **VM → Removable Devices → CD/DVD → Disconnect**, then press **Enter** in the guest.
4. At the Ubuntu login prompt, sign in as the **local user created during installation**. In the Ubuntu guest console run `sudo poweroff`. Once the VM powers off, start it again. Record a pass when the login prompt returns. [Ubuntu Server installation guide](https://ubuntu.com/server/docs/tutorial/basic-installation/)

## 4. Create the Windows Server test VM

Use licensed Windows Server 2025 media or schedule the **180-day evaluation** before installing. Microsoft requires internet activation within **10 days** of installation for evaluation media. If evaluation timing is pending, complete the Ubuntu boot and leave the Windows checks marked **UNVERIFIED**. [Microsoft Windows Server 2025 Evaluation Center](https://www.microsoft.com/en-us/evalcenter/evaluate-windows-server-2025)

1. Download the **64-bit Windows Server 2025 ISO** and save it as `D:\Lab\ISO\Windows-Server-2025-x64.iso`. In File Explorer, **View → Show → File name extensions** displays the actual extension before renaming.
2. In **VMware Workstation Pro**, select **File → New Virtual Machine → Typical → I will install the operating system later**. Select **Microsoft Windows → Windows Server 2025**. Set the name to `lab-test-windows`, the location to `D:\Lab\VMs\lab-test-windows`, and create a single **64 GB** virtual disk.
3. In **VM → Settings → Hardware**, set **8192 MB RAM** and **1 processor** with **2 cores per processor**. Set **CD/DVD** to use `D:\Lab\ISO\Windows-Server-2025-x64.iso` and connect at power on. Configure the adapters using the [same NAT and LAN segment settings](#configure-both-adapters-while-the-vm-is-powered-off). Record the Windows VM’s second adapter MAC address.
4. Power on the VM. Select the licensed or evaluation edition with **Desktop Experience**. Choose the single **64 GB** virtual disk as the destination. Finish setup, set the guest’s local Administrator password, and sign in. If setup shows additional disks or the expected disk is missing, stop before selecting a destination.
5. From the guest desktop, select **Start → Power → Shut down**, then power the VM on again in Workstation. Record whether sign-in works. Start both guests and run the [network verification](verify.md#windows-host-and-disposable-guests).

[Windows Server installation guide](https://learn.microsoft.com/en-us/windows-server/get-started/install-windows-server)

## Completion

Phase 00 on Windows is complete when both VMs cold boot, Windows Server reaches Ubuntu on the LAN segment, and Windows Server reaches HTTPS through NAT. Record actual results and any open items in [`docs/phases/00-inventory/inventory-results.md`](inventory-results.md). Both leads review the record before permanent Windows VMs are provisioned.
