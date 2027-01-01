# Verify phase 00

## Linux host

Run the block on the **physical Linux host**, as the **Linux lead’s regular user with system libvirt access**.

```bash
virsh -c qemu:///system pool-list --all --details
virsh -c qemu:///system net-list --all
ip -4 route show table all
```

Enter the selected pool name and its existing directory or mount when prompted. The first command prints the pool configuration, including the target path for a directory-backed pool. The second reports free space on its filesystem.

```bash
read -r -p 'libvirt pool name: ' pool
virsh -c qemu:///system pool-dumpxml "$pool"
read -r -p 'Existing pool directory or its mount: ' pool_path
df -hT -- "$pool_path"
```

Confirm the pool is reachable and record the real storage path and available space. Compare the routes and existing libvirt networks with the [proposed CIDRs](../../00-architecture/network.md). [virsh reference](https://libvirt.org/manpages/virsh.html)

## Windows host and disposable guests

### 1. Physical Windows host

Open **VMware Workstation Pro** as the **Windows user who created the VMs**. In the library, confirm `lab-test-linux` and `lab-test-windows` are both powered on. Verify that adapter 1 is NAT and adapter 2 is on `lab-phase00` for both VMs. Keep both guests running through the remaining checks.

### 2. Ubuntu VM

On **lab-test-linux**, sign in as the **local user created during Ubuntu installation**. Run:

```bash
ip -br link
```

Identify the second adapter by matching its MAC address to the value recorded in Workstation. For example, `00:50:56:aa:bb:cc` in Ubuntu may appear without colons in the VMware UI. The first column of the matching row is the Linux interface name.

After the subnet review passes, paste the following block. Enter the matching interface name when prompted. Expect `10.20.0.253/24` on that interface.

```bash
read -r -p 'LAN segment interface name: ' lab_iface
sudo ip link set dev "$lab_iface" up
sudo ip address replace 10.20.0.253/24 dev "$lab_iface"
ip -br -4 address show dev "$lab_iface"
```

Apply the temporary address again after an Ubuntu reboot. [Ubuntu ip-address reference](https://manpages.ubuntu.com/manpages/noble/en/man8/ip-address.8.html)

### 3. Windows Server VM

On **lab-test-windows**, sign in as the **guest’s local Administrator**. Open **Windows PowerShell as administrator inside the guest**, then run:

```powershell
Get-NetAdapter | Format-Table Name, MacAddress, Status
```

Match the second adapter’s MAC address from Workstation to the `MacAddress` column. Windows prints the address with hyphens. Enter the corresponding **Name** when prompted and leave the NAT adapter on automatic addressing.

```powershell
$LabAdapter = Read-Host 'LAN segment adapter name'
if (-not (Get-NetIPAddress -InterfaceAlias $LabAdapter -IPAddress '10.20.0.254' -ErrorAction SilentlyContinue)) {
    New-NetIPAddress -InterfaceAlias $LabAdapter -IPAddress '10.20.0.254' -PrefixLength 24
}
Get-NetIPAddress -InterfaceAlias $LabAdapter -AddressFamily IPv4 |
    Select-Object IPAddress, PrefixLength, AddressState
```

Expect `10.20.0.254` with prefix length `24`. Wait for the address state to become `Preferred` before running the following checks. If it shows `Tentative`, rerun the address display command after a few seconds.

```powershell
Test-NetConnection -ComputerName '10.20.0.253' -InformationLevel Detailed
Test-NetConnection -ComputerName 'www.microsoft.com' -Port 443
```

The private probe passes when `SourceAddress` is `10.20.0.254` and `PingSucceeded` is `True`. The internet probe passes when `TcpTestSucceeded` is `True`. Leave the LAN segment adapter without a default gateway. [Get-NetIPAddress](https://learn.microsoft.com/en-us/powershell/module/nettcpip/get-netipaddress) · [New-NetIPAddress](https://learn.microsoft.com/en-us/powershell/module/nettcpip/new-netipaddress) · [Test-NetConnection](https://learn.microsoft.com/en-us/powershell/module/nettcpip/test-netconnection)

## Joint sign-off

Record each test, the proposed region and cost, and the final storage and subnet review in the [inventory record](inventory-results.md). Both leads check the other lead’s evidence. Flag unrun checks as **UNVERIFIED**.
