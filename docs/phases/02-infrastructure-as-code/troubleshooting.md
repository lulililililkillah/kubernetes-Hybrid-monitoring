# Troubleshoot Phase 02

| Symptom | Check |
|---|---|
| Provider init fails | Verify the controller version, provider lock files, and access to the OpenTofu registry. Keep the locked version when retrying. |
| Pool space drops unexpectedly | Compare the pool allocation with filesystem free space. Sparse virtual disks still consume physical space as guests write. Pause further applies before widening the footprint. |
| Gateway has no DHCP lease | Confirm the uplink network is active and provides NAT/DHCP. Compare the leased MAC with the OpenTofu output and inspect cloud-init via the VM console. |
| Console shows the installer after reboot | Confirm the expected disk was created and checked. For a bootstrap ISO, verify its intended boot order and avoid recreating the persistent volume. |
| AWS authentication fails | Verify the selected lab profile and refresh its login. Re-run `aws sts get-caller-identity` before retrying a plan. |
| Lightsail rejects the bundle or blueprint | Query the selected region again and verify a compatible public IPv4 Linux bundle, blueprint and availability zone. Review the new cost before applying. |
| VMware guest loses the uplink after Netplan changes | Use the guest console. Match adapter MACs, verify only the NAT interface requests DHCP, and restore the backed-up Netplan file if needed. |
