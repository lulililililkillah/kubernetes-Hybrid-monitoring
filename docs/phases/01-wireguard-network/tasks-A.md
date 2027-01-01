# Linux lead — hub and Linux peer

Run the controller commands from the repository root on the physical Linux host as the Linux lead. The Linux gateway uses the `labadmin` account. The Ubuntu Lightsail blueprint normally uses the `ubuntu` account. Confirm SSH host fingerprints through the VM or AWS console before enrollment.

1. Prepare the [controller tools and local input files](../02-infrastructure-as-code/tasks-A.md). Copy `automation/network/inventory.example.yml` and `automation/network/peers.example.yml` to `lab.local/inventory.yml` and `lab.local/peers.yml`. Replace documentation IPs with the approved management addresses. Set `ansible_ssh_private_key_file` per host to its operator key's absolute path if required. The paths and peer inventory stay local.
2. Verify sudo access and record `sysctl -n net.ipv4.ip_forward` on both routers before changing them. Verify AWS allows UDP 51820 and limited bootstrap SSH. Retain the AWS console or a source-scoped recovery connection until private SSH passes.
3. Generate per-host WireGuard keys and record only the displayed public keys under their site names in `lab.local/peers.yml`.

   ```bash
   ansible-playbook -i lab.local/inventory.yml --limit 'hub,linux-gateway' automation/network/keys.yml
   ```

4. Set `lab_hub_endpoint` to the approved AWS public IPv4 or DNS name. Run the configuration playbook. It checks key ownership, validates nftables and DNS syntax, then configures forwarding and starts WireGuard.

   ```bash
   ansible-playbook -i lab.local/inventory.yml --limit 'hub,linux-gateway' -e @lab.local/peers.yml automation/network/configure.yml
   ```

5. Check private SSH from the Linux controller before closing public SSH. Add these entries to the Linux lead's local SSH configuration under `~/.ssh/config`. Replace `LINUX_GATEWAY_UPLINK_IP` with the libvirt DHCP lease address and use the actual local key paths.

   ```sshconfig
   Host hybrid-lab-linux
       HostName LINUX_GATEWAY_UPLINK_IP
       User labadmin
       IdentityFile ~/.ssh/hybrid-lab-gateway
       IdentitiesOnly yes

   Host hybrid-lab-hub
       HostName 10.200.0.1
       User ubuntu
       IdentityFile ~/.ssh/hybrid-lab-hub
       IdentitiesOnly yes
       ProxyJump hybrid-lab-linux
   ```

   Run `ssh hybrid-lab-hub` and confirm the host key matches the public bootstrap connection. The jump gateway uses `10.200.0.2` as the source, which the hub firewall permits for TCP 22. Set the hub inventory's `ansible_host` to `hybrid-lab-hub`, test Ansible over that path, and retain an independent recovery path. Then set `bootstrap_ssh = false` and apply the reviewed AWS plan.

6. Add the verified Windows public key to the local peer file, then reapply the hub and Linux configurations. Run the [full verification](verify.md) after the Windows lead brings up the third peer.
