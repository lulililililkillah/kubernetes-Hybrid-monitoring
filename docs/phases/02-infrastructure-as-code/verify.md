# Verify Phase 02

## Repository checks

From the repository root on the **Linux controller** as the **Linux lead**, activate the controller environment and run:

```bash
. .venv/bin/activate
bash tests/validate.sh
```

Expect all topology and template tests to pass, all Ansible playbooks to pass syntax checking, and both provider roots to pass OpenTofu validation. GitHub Actions also runs the kernel networking test on a hosted Ubuntu runner.

## Live Linux gateway

On the **physical Linux host** as the **Linux lead with libvirt access**, run these commands from the repository root:

```bash
gateway=$(tofu -chdir=infra/libvirt output -state="$PWD/lab.local/libvirt.tfstate" -raw gateway_name)
uplink_mac=$(tofu -chdir=infra/libvirt output -state="$PWD/lab.local/libvirt.tfstate" -raw gateway_uplink_mac)
lan=$(tofu -chdir=infra/libvirt output -state="$PWD/lab.local/libvirt.tfstate" -raw lan_network)
virsh -c qemu:///system domstate "$gateway"
virsh -c qemu:///system net-info "$lan"
virsh -c qemu:///system net-dhcp-leases default "$uplink_mac"
```

Expect a running gateway, an active private LAN, and a lease for the uplink MAC. Replace `default` if a different NAT network was selected. SSH to that leased address as `labadmin` with the configured key. Verify the host identity via the VM console before accepting its key.

In the **Ubuntu gateway guest**, as **labadmin**, run:

```bash
cloud-init status --wait
ip -br -4 address
ip -4 route show default
timedatectl show -p NTPSynchronized
```

Expect cloud-init `status: done`, a DHCP address on `labwan0`, `10.10.0.1/24` on `lablan0`, and the default route on the uplink. The clock should report `NTPSynchronized=yes` after the first sync.

On the **physical Linux controller** run the original plan again with the same variables and state:

```bash
tofu -chdir=infra/libvirt plan -input=false -detailed-exitcode \
  -state="$PWD/lab.local/libvirt.tfstate" \
  -var-file="$PWD/lab.local/libvirt.local.tfvars"
```

OpenTofu returns 0 for no changes, 1 for an error, and 2 for a change. Inspect any unexpected changes before continuing.

## AWS and VMware

After AWS apply, run this on the **Linux controller** as the **authenticated lab AWS operator**:

```bash
aws lightsail get-instance-port-states --instance-name hybrid-lab-hub --region "$HYBRID_LAB_REGION"
```

Check UDP 51820 and the scoped bootstrap SSH rule. Repeat after private SSH works and bootstrap SSH is removed. Record the active bundle, rate, and approval evidence. [Lightsail port states](https://docs.aws.amazon.com/cli/latest/reference/lightsail/get-instance-port-states.html)

On the **physical Windows host**, use **Windows PowerShell as the Windows account that owns the VMware VMs**:

```powershell
Get-Item -LiteralPath 'D:\Lab\VMs\lab-windows-gateway\lab-windows-gateway.vmx'
```

Expect the VMX file at that path. In the **Ubuntu gateway VM console**, sign in as the **local Ubuntu administrator** and check `ip -br -4 address` and `ip -4 route show default`. Expect `10.20.0.1/24` on `lablan0` and the default route on `labwan0`. Follow the live checks in [Phase 01](../01-wireguard-network/verify.md).
