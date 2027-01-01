# Verify phase 00

## Linux host

Run on the **physical Linux host**, as **the Linux lead’s regular user with system libvirt access**.

```bash
virsh -c qemu:///system pool-list --all --details
virsh -c qemu:///system net-list --all
ip -4 route show table all
```

Replace the input paths with the pool details you observed. The first command prints the selected pool configuration, including the target path for a directory-backed pool. The second command reports usable filesystem capacity.

```bash
read -r -p 'libvirt pool name: ' pool
virsh -c qemu:///system pool-dumpxml "$pool"
read -r -p 'Existing pool directory or its mount: ' pool_path
df -hT -- "$pool_path"
```

Expect the chosen pool to be reachable and its storage to be accounted for. Compare the route prefixes and existing libvirt networks with the [proposed CIDRs](../../00-architecture/network.md). [virsh reference](https://libvirt.org/manpages/virsh.html)

## Windows host and disposable guests

### 1. Physical Windows machine

Keep both VM windows running. On your **physical Windows machine**, open Windows PowerShell from Start as the **Windows user who created the VMs** and paste the block below.

```powershell
$VBoxManage = 'C:\Program Files\Oracle\VirtualBox\VBoxManage.exe'
& $VBoxManage --version
& $VBoxManage list runningvms
```

Expect version `7.2.24` and both names, `lab-test-linux` and `lab-test-windows`. If you installed VirtualBox elsewhere, change the first line to the full path of your copy of `VBoxManage.exe`.

### 2. Ubuntu VM

Click the **lab-test-linux** VM window and sign in as **the Ubuntu user you created during installation**. Run `ip -br link`. Find the row whose MAC address matches the Adapter 2 MAC address you wrote down in [the VM setup](tasks-B.md#3-create-and-boot-the-ubuntu-test-vm). For example, `080027AABBCC` in VirtualBox appears as `08:00:27:aa:bb:cc` in Ubuntu. The first column of that row is the interface name.

After we clear the route review, paste this block and enter that interface name when prompted. For sudo, use the password for your Ubuntu user.

```bash
read -r -p 'Internal-network interface name: ' lab_iface
sudo ip link set dev "$lab_iface" up
sudo ip address add 10.20.0.253/24 dev "$lab_iface"
ip -br -4 address show dev "$lab_iface"
```

Expect `10.20.0.253/24` on the internal adapter. On a retry after a reboot, the temporary Linux address has to be reapplied. [ip address](https://manpages.ubuntu.com/manpages/noble/en/man8/ip-address.8.html)

### 3. Windows Server VM

Click the **lab-test-windows** VM window, sign in as the **guest’s local Administrator**, and open **Windows PowerShell → Run as administrator** from Start inside that guest. Paste the first command below and find the row with the MAC address you wrote down for this VM’s Adapter 2. Windows shows MAC addresses with hyphens. Copy that row’s **Name** so you can enter it at the prompt in the next block.

```powershell
Get-NetAdapter | Format-Table Name, MacAddress, Status
```

Paste this block and enter the copied adapter name. It sets the address on the internal adapter.

```powershell
$LabAdapter = Read-Host 'Internal-network adapter name'
New-NetIPAddress -InterfaceAlias $LabAdapter -IPAddress '10.20.0.254' -PrefixLength 24
Test-NetConnection -ComputerName '10.20.0.253' -InformationLevel Detailed
Test-NetConnection -ComputerName 'www.microsoft.com' -Port 443
```

Expect the private probe to show `SourceAddress` as `10.20.0.254` and `PingSucceeded` as `True`. Expect the HTTPS probe to show `TcpTestSucceeded` as `True` using the NAT adapter. Leave the internal adapter without a default gateway. If retrying on the same VM, skip `New-NetIPAddress` once that address is assigned. [New-NetIPAddress](https://learn.microsoft.com/en-us/powershell/module/nettcpip/new-netipaddress) · [Test-NetConnection](https://learn.microsoft.com/en-us/powershell/module/nettcpip/test-netconnection)

## Joint sign-off

Each lead records the other’s observed results. Record the proposed region and cost, Linux storage plan, Windows VM disk location, and subnet review outcome. Flag any unrun command or unresolved gate as **UNVERIFIED**, with the reason and who owns the next check.
