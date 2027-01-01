# Windows lead — VMware gateway and guest inventory

## Create the permanent Ubuntu router

On the **physical Windows host**, use **VMware Workstation Pro as the Windows account that owns the lab VMs**. Follow the [Phase 00 Ubuntu installation sequence](../00-inventory/tasks-B.md#3-create-the-ubuntu-test-vm) with the values below.

| Setting | Value |
|---|---|
| VM name | `lab-windows-gateway` |
| VM folder | `D:\Lab\VMs\lab-windows-gateway` |
| VM configuration | `D:\Lab\VMs\lab-windows-gateway\lab-windows-gateway.vmx` |
| Ubuntu ISO | `D:\Lab\ISO\ubuntu-24.04.5-live-server-amd64.iso` |
| CPU / RAM / disk | 2 vCPUs, 1 GiB RAM, 20 GB virtual disk |
| Adapter 1 | **NAT**, connect at power on |
| Adapter 2 | **LAN segment** named `hybrid-lab-windows`, connect at power on |

1. Open **VM → Settings** and record the separate MAC addresses for adapters 1 and 2. Boot Ubuntu. In the **Ubuntu gateway VM console**, sign in as the **installer-created user with sudo access** and run `ip -br link` to match both MAC addresses.
2. Back up the active Netplan YAML to a protected location outside `/etc/netplan`. Use `automation/network/windows-gateway-netplan.example.yaml` as the new configuration in `/etc/netplan/90-hybrid-lab.yaml`. Replace both example MAC addresses. A pre-existing file that also configures these same adapters must be moved out of `/etc/netplan` after backing it up. Keep unrelated config. For a cloud-init generated networking file, disable cloud-init network management before replacing it, then record that choice.
3. Stay on the VM console while checking and applying the configuration. Run the following as the **local Ubuntu lab administrator**.

   ```bash
   sudo chmod 600 /etc/netplan/90-hybrid-lab.yaml
   sudo netplan generate
   sudo netplan try --timeout 60
   ip -br -4 address
   ip -4 route show default
   ```

   Accept `netplan try` only if the expected interfaces appear and the NAT uplink retains its default route. Expect `lablan0` at `10.20.0.1/24` and `labwan0` on VMware NAT. If the check fails, wait for rollback and review the MAC addresses and existing Netplan files. Then run the [Phase 01 Windows gateway automation](../01-wireguard-network/tasks-B.md).

## Prepare the remaining VM layout

Use the Phase 00 Workstation wizard and place each VM in its own folder. Permanent guests attach to `hybrid-lab-windows`. Internet access goes through the gateway at `10.20.0.1`. Enable VM power-on and install each operating system when its phase begins, so operating-system evaluation clocks match the work.

| Guest | Full folder on Windows | RAM | Address |
|---|---|---:|---|
| DC01 | `D:\Lab\VMs\DC01` | 4 GiB | 10.20.0.10 |
| Windows admin workstation | `D:\Lab\VMs\lab-win-admin` | 6 GiB | 10.20.0.11 |
| SMB member server | `D:\Lab\VMs\lab-files` | 3 GiB | 10.20.0.12 |
| kubeadm control plane | `D:\Lab\VMs\lab-win-control` | 3 GiB | 10.20.0.20 |
| kubeadm Linux worker | `D:\Lab\VMs\lab-win-linux-worker` | 3 GiB | 10.20.0.21 |
| kubeadm Windows worker | `D:\Lab\VMs\lab-win-worker` | 8 GiB | 10.20.0.22 |

[Netplan commands](https://netplan.readthedocs.io/en/stable/netplan-try/) · [VMware Workstation documentation](https://techdocs.broadcom.com/us/en/vmware-cis/desktop-hypervisors/workstation-pro.html)
