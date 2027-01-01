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

On the **physical Windows host**, as the **Windows lead’s normal interactive user who created the VMs**, run in Windows PowerShell. Keep both test guests running for the check.

```powershell
$VBoxManage = Join-Path $env:ProgramFiles 'Oracle\VirtualBox\VBoxManage.exe'
& $VBoxManage --version
& $VBoxManage list runningvms
```

Expect the approved VirtualBox build and both guest names. If we chose a custom install directory, use the full path to its `VBoxManage.exe`. Match each guest’s internal adapter MAC address from VirtualBox Manager to its interface inside the guest before assigning any address.

On the **disposable Ubuntu guest**, as the **installer-created user with sudo access**, enter the internal adapter’s interface name when prompted. These addresses are reserved for this disposable test. Only use the committed Windows LAN prefix after the route review passes.

```bash
ip -br link
read -r -p 'Internal-network interface name: ' lab_iface
sudo ip link set dev "$lab_iface" up
sudo ip address add 10.20.0.253/24 dev "$lab_iface"
ip -br -4 address show dev "$lab_iface"
```

Expect `10.20.0.253/24` on the internal adapter. On a retry after a reboot, the temporary Linux address has to be reapplied. [ip address](https://manpages.ubuntu.com/manpages/noble/en/man8/ip-address.8.html)

On the **disposable Windows Server guest**, run Windows PowerShell as the **guest’s local administrator**. Enter the name of the internal adapter identified by its MAC address. Leave the NAT adapter’s settings alone.

```powershell
Get-NetAdapter | Format-Table Name, MacAddress, Status

$LabAdapter = Read-Host 'Internal-network adapter name'
New-NetIPAddress -InterfaceAlias $LabAdapter -IPAddress '10.20.0.254' -PrefixLength 24
Test-NetConnection -ComputerName '10.20.0.253' -InformationLevel Detailed
Test-NetConnection -ComputerName 'www.microsoft.com' -Port 443
```

Expect the private probe to show `SourceAddress` as `10.20.0.254` and `PingSucceeded` as `True`. Expect the HTTPS probe to show `TcpTestSucceeded` as `True` using the NAT adapter. Leave the internal adapter without a default gateway. If retrying on the same VM, skip `New-NetIPAddress` once that address is assigned. [New-NetIPAddress](https://learn.microsoft.com/en-us/powershell/module/nettcpip/new-netipaddress) · [Test-NetConnection](https://learn.microsoft.com/en-us/powershell/module/nettcpip/test-netconnection)

## Joint sign-off

Each lead records the other’s observed results. Record the proposed region and cost, Linux storage plan, Windows VM disk location, and subnet review outcome. Flag any unrun command or unresolved gate as **UNVERIFIED**, with the reason and who owns the next check.
