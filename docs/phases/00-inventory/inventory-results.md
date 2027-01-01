# Phase 00 inventory record

Update the result column after each check. Use **PASS**, **FAIL**, or **UNVERIFIED** and include the observed value or the next action. Record only the relevant prefix if routing overlaps. Keep raw route tables, license keys, passwords, and private keys outside the repository.

| Check | Result and evidence |
|---|---|
| Windows D: filesystem, health, and free space | UNVERIFIED |
| Windows D: and E: disk numbers | UNVERIFIED |
| Linux libvirt pool path and free capacity | `/var/lib/libvirt/images` on Btrfs, about 77 GiB available in `df` on 2027-01-01. PASS for the disposable gateway. Comfortable tier remains open. [Validation evidence](../02-infrastructure-as-code/validation.md) |
| Home, VPN, virtual, and cloud subnet overlap review | UNVERIFIED |
| VMware Workstation Pro version and build | UNVERIFIED |
| Ubuntu VM cold boot and sign-in | UNVERIFIED |
| Windows Server VM cold boot and sign-in | UNVERIFIED |
| Windows Server to Ubuntu ping on `lab-phase00` | UNVERIFIED |
| Windows Server HTTPS through NAT | UNVERIFIED |
| AWS region, quoted rate, and estimated spend | UNVERIFIED |
| Linux lead review | UNVERIFIED |
| Windows lead review | UNVERIFIED |
