# AWS Lightsail pilot

On **2027-01-02 UTC**, the lab profile authenticated. No matching hub appeared in the 15 Lightsail regions that the profile could query. The operator approved a 2 GiB Ubuntu pilot for WireGuard and k3s in Paris at the checked **$12 USD/month** bundle rate. The approved public IPv4 bundle was `small_3_0`, with blueprint `ubuntu_24_04` in `eu-west-3a`. This pilot covers routing and k3s. The 8 GiB observability capacity test remains separate. [AWS Lightsail pricing](https://aws.amazon.com/lightsail/pricing/)

## Provisioning

The reviewed OpenTofu plan created one hub, one imported RSA key, and one public ingress resource. Lightsail rejected the first plan because the instance and key pair shared a name. Only the new key had been created. The corrected plan replaced that unused key with `hybrid-lab-hub-ssh` and created the same `hybrid-lab-hub` instance at the approved bundle and price.

The AWS API reported the hub running. Public ingress contained UDP 51820 and temporary TCP 22 limited to the operator's current IPv4 address. The capture omits IP addresses and credentials.

![Fedora terminal showing the current instance and bundle alongside the recorded temporary bootstrap ingress](../../evidence/phase-04-aws-pilot-boot.png)

The AWS API initially returned an empty SSH host-key list. The temporary rule added the `lightsail-connect` alias for browser verification. After AWS published the host keys, the controller pinned them and successfully authenticated with strict SSH checking. [Lightsail firewall rules](https://docs.aws.amazon.com/lightsail/latest/userguide/amazon-lightsail-editing-firewall-rules.html)

## Live Linux-side acceptance

- The Linux gateway and hub passed 1380-byte IPv4 probes in both directions during the initial pilot checks. The captured rerun below had one missing reply on the gateway-to-hub probe. Each router resolved its local lab records, and the Linux peer resolved the hub record over WireGuard. The Windows peer was outside this run.
- Private SSH worked via the Linux gateway. The provider planned to replace its port resource when removing SSH, so the live change used Lightsail's atomic port update with only UDP 51820. Both bootstrap SSH sources were removed. Private SSH was tested again, and a refresh-only apply followed by a normal OpenTofu plan reported no changes. [Lightsail port update](https://docs.aws.amazon.com/cli/latest/reference/lightsail/put-instance-public-ports.html)
- The pinned k3s `v1.36.8+k3s1` server had one Ready control-plane/etcd node at `10.200.0.1`. The embedded etcd snapshot list was reachable, and the API, CoreDNS service query, and ClusterIP HTTP probe passed over a localhost-only SSH forward through the private connection.
- The initial Lightsail cloud-init run reported a script-stage error. The hub playbook applied the explicit SSH restrictions and verified that root, password and keyboard-interactive SSH logins are disabled. Private operator SSH and the k3s readiness endpoint both passed afterward.

![Live controller terminal showing the WireGuard path, the 1-of-2 hub probe from the captured rerun, sole public UDP port, and k3s acceptance](../../evidence/phase-04-aws-pilot-acceptance.png)

The captured rerun received one of two 1380-byte replies on the gateway-to-hub probe and both replies on the hub-to-gateway probe. The cause of the missed reply is unknown. Private SSH and the k3s smoke test passed in the same run. After the permanent Linux gateway cutover, three repeated three-packet 1380-byte probes in each direction returned 3/3 replies with 0% loss ([clean probe record](../../evidence/phase-04-wireguard-clean-probe.txt)); the [permanent-gateway acceptance](linux-cutover.md#gateway-setup) also shows 0% loss in both directions. The permanent-path reruns recorded no loss.

To repeat the permanent-path check, run three rounds from the controller using the pinned SSH configuration:

```bash
for round in 1 2 3; do
  ssh -F lab.local/aws-pilot/ssh-config hybrid-lab-linux \
    'ping -4 -I wg0 -M do -s 1352 -c 3 -W 2 10.200.0.1'
  ssh -F lab.local/aws-pilot/ssh-config hybrid-lab-hub \
    'ping -4 -I wg0 -M do -s 1352 -c 3 -W 2 10.200.0.2'
done
```

Check each summary for all three replies and zero loss.

## Local handoff

- Work from the Fedora controller. The protected directory `lab.local/aws-pilot/` contains `pilot.tfstate`, the active `pilot-private.local.tfvars.json` with `bootstrap_ssh=false`, the verified host keys, and the operator RSA key. Use the `homelab-aws` profile and `eu-west-3`. Preserve the state before any later apply or teardown.
- Use `ssh -F lab.local/aws-pilot/ssh-config hybrid-lab-hub` for management and the [k3s acceptance commands](verify.md#aws-hub) to repeat the health checks. The jump path now uses the [permanent Linux gateway](linux-cutover.md#gateway-setup). Its cutover rerun passed.
- Complete the Windows peer enrollment and [three-site verification](../01-wireguard-network/verify.md) when the Windows site is available. The pilot is running at the approved bundle rate.
