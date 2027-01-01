# Windows lead — first session

I need you to check the Windows machine, then show that it can run two test VMs that can reach each other. Start with step 1 today. You can send me the inventory before downloading anything.

| What goes there | Full path on the physical Windows machine |
|---|---|
| Downloaded installers and ISO files | `D:\Lab\ISO` |
| VirtualBox installer | `D:\Lab\ISO\VirtualBox-7.2.24-175303-Win.exe` |
| Ubuntu Server ISO | `D:\Lab\ISO\ubuntu-24.04.5-live-server-amd64.iso` |
| Windows Server 2025 ISO, after renaming it locally | `D:\Lab\ISO\Windows-Server-2025-x64.iso` |
| Ubuntu test VM folder | `D:\Lab\VMs\lab-test-linux` |
| Windows Server test VM folder | `D:\Lab\VMs\lab-test-windows` |
| VirtualBox command, for the default install location | `C:\Program Files\Oracle\VirtualBox\VBoxManage.exe` |

## 1. Check the physical Windows machine

1. Click **Start**, type **Windows PowerShell**, right-click **Windows PowerShell**, and choose **Run as administrator**. Choose **Yes** if Windows asks for confirmation.
2. Paste the whole block below. Press **Enter** if the last line is still waiting. These commands only read your machine’s configuration.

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

3. Look for **Healthy** beside `D:` in the first table. In the second table, compare the `DiskNumber` for D and E. If the numbers match, both drives are on the same physical disk.
4. Check the `DestinationPrefix` column against our [network plan](../../00-architecture/network.md). In particular, look for `10.20.0.0/24` or a wider home or VPN route that covers it, such as `10.0.0.0/8`. The ordinary `0.0.0.0/0` default route is expected. If you’re unsure about a prefix, send me that prefix and the adapter name so we can check it together.
5. Send me the first two tables and any possible subnet conflicts. Keep the full routing table on your machine. If D: is missing or unhealthy, or a home/VPN route overlaps the planned range, pause here so we can agree on the correct disk or subnet.

[Storage volume command](https://learn.microsoft.com/en-us/powershell/module/storage/get-volume) · [Disk partition command](https://learn.microsoft.com/en-us/powershell/module/storage/get-partition) · [Routing table command](https://learn.microsoft.com/en-us/powershell/module/nettcpip/get-netroute)

## 2. Install VirtualBox and download Ubuntu

1. In the same **administrator PowerShell on the physical Windows machine**, paste this block. Expect the two directories to appear on D:.

```powershell
New-Item -ItemType Directory -Force -Path 'D:\Lab\ISO', 'D:\Lab\VMs'
Get-Item -LiteralPath 'D:\Lab\ISO', 'D:\Lab\VMs' | Select-Object FullName
```

2. On the physical Windows machine, download **VirtualBox-7.2.24-175303-Win.exe** from [Oracle’s release directory](https://download.virtualbox.org/virtualbox/7.2.24/) and **ubuntu-24.04.5-live-server-amd64.iso** from the [Ubuntu Server download page](https://releases.ubuntu.com/24.04/). Save both under `D:\Lab\ISO`. If the browser saves them to Downloads, cut the files from Downloads and paste them into that folder.
3. Open File Explorer, paste `D:\Lab\ISO` in the address bar, and press **Enter**. Double-click the VirtualBox installer. Accept the default install location and finish the install. The network driver installation can briefly interrupt the host’s connection. Keep Windows security settings enabled. Open **Oracle VirtualBox Manager** from Start when the installer finishes. [Oracle installation and new VM guide](https://download.virtualbox.org/virtualbox/7.2.24/UserManual.pdf)

## 3. Create and boot the Ubuntu test VM

1. In **VirtualBox Manager** on the physical Windows machine, click **New**. Enter `lab-test-linux` as the VM name, `D:\Lab\VMs` as the Machine Folder, and select `D:\Lab\ISO\ubuntu-24.04.5-live-server-amd64.iso` as the ISO Image. Use the detected Ubuntu 64-bit guest type. Clear **Install OS Using Unattended Installation** so we can walk through the installer ourselves.
2. Set **Base Memory** to **2048 MB** and **Processors** to **2**. Create a new virtual disk of **20 GB**. Leave preallocation off so the disk file grows as it is used. Finish the wizard. Expect VirtualBox to store the VM under `D:\Lab\VMs\lab-test-linux`.
3. With `lab-test-linux` powered off, select it and open **Settings → Network**. Under **Adapter 1**, enable the adapter and select **NAT** in **Attached to**. Under **Adapter 2**, enable the adapter, select **Internal Network**, and type `lab-phase00` in the network name field. Check **Cable Connected** if shown. Open Adapter 2’s advanced settings and write down its **MAC Address** for the guest test. Click **OK**.
4. Select `lab-test-linux` and click **Start**. Work inside the VM window. Choose your language and keyboard, choose **Ubuntu Server**, and leave the NAT adapter on automatic IPv4. The second adapter can remain unconfigured during installation.
5. On the storage screen, select **Use an entire disk** only after you see the new virtual disk of about **20 GB**. Create a local user you can sign in with, use `lab-test-linux` as the server name, and leave optional packages at the defaults. Choose **Reboot Now** when the installer finishes. If prompted to remove the installation medium, eject the ISO in the VM window’s **Devices → Optical Drives** menu, then press **Enter**.
6. Sign in to Ubuntu. In the Ubuntu VM console, run `sudo poweroff` as the local user you created in the installer. Once VirtualBox shows **Powered Off**, click **Start** again. A login prompt on both boots is a pass. If it returns to the installer, check whether the ISO is still attached. If either boot fails, send me the exact on-screen error.

[Ubuntu Server installer screens](https://ubuntu.com/server/docs/tutorial/basic-installation/) · [VirtualBox VM and networking guide](https://download.virtualbox.org/virtualbox/7.2.24/UserManual.pdf)

## 4. Create the Windows Server test VM with me

Use a licensed disposable Windows Server 2025 test guest if one is available. If we use Microsoft’s **180-day evaluation**, agree with me on the install date first and activate it online within **10 days**. If we haven’t agreed on timing, send your Ubuntu results now and leave the Windows test **UNVERIFIED**. [Microsoft evaluation terms and downloads](https://www.microsoft.com/en-us/evalcenter/evaluate-windows-server-2025)

1. Download the **64-bit Windows Server 2025 ISO**. Save it under `D:\Lab\ISO`. For the path in these instructions, rename the file to `Windows-Server-2025-x64.iso` in File Explorer. Show file extensions first via **View → Show → File name extensions** so you can see the actual `.iso` ending.
2. On the physical Windows machine, open **VirtualBox Manager → New**. Use `lab-test-windows` as the name, `D:\Lab\VMs` as the Machine Folder, and `D:\Lab\ISO\Windows-Server-2025-x64.iso` as the ISO Image. Clear **Install OS Using Unattended Installation**. Set **8192 MB RAM**, **2 processors**, and a **64 GB** disk with preallocation off. Expect the VM files under `D:\Lab\VMs\lab-test-windows`.
3. Open **Settings → Network** on the powered-off Windows Server VM. Set **Adapter 1** to **NAT** and **Adapter 2** to **Internal Network** with the exact name `lab-phase00`. Enable both adapters. Write down Adapter 2’s **MAC Address** from its advanced settings.
4. Start the VM. In the Windows Server installer, choose the edition that matches the media and license. Choose **Desktop Experience** for this disposable test so the PowerShell and network screens are easy to find. Select the new virtual disk of about **64 GB** as the destination. Finish setup, set the guest’s local Administrator password, and sign in. If setup shows unexpected disks, stop before selecting a destination. [Windows Server installer screens](https://learn.microsoft.com/en-us/windows-server/get-started/install-windows-server)
5. In the Windows Server desktop, use **Start → Power → Shut down**, then start the VM again in VirtualBox Manager and confirm sign-in still works. Start both test VMs and open the [guest network checks](verify.md#windows-host-and-disposable-guests). The checks say when to use the physical host, the Ubuntu VM, and the Windows Server VM. Send me the results before we provision the permanent Windows VMs.

## What to send me

Paste this into our chat and fill in what you have. Leave any test you haven’t run as **UNVERIFIED**.

```text
D: free space and health:
D: and E: disk numbers:
Overlapping route, if any:
VirtualBox version:
Ubuntu cold boot result:
Windows cold boot result:
Windows VM to Ubuntu VM ping:
Windows VM internet test:
Exact error, if any:
```

Once we’ve both verified the results, record the sanitized summary in `docs/phases/00-inventory/inventory-results.md` in the repo. Keep passwords, keys, licenses, and complete host route output out of the summary.
