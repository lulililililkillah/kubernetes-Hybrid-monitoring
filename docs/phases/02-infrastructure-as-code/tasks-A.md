# Linux lead — controller, KVM and AWS

## Prepare the controller

On the **physical Linux host**, work from the repository root as the **Linux lead**. Install the OpenTofu CLI pinned in [versions.md](../../versions.md) using the upstream release and checksum. Confirm `tofu version` reports `1.13.14` and use a Python 3.14 controller environment. The repository includes independent OpenTofu roots under `infra/libvirt` and `infra/aws`.

```bash
python3 -m venv .venv
. .venv/bin/activate
python3 -m pip install -r automation/requirements.txt
mkdir -p lab.local
chmod 700 lab.local
bash tests/validate.sh
```

Keep private SSH keys in the operator's protected SSH directory. Keep `lab.local/` outside the reviewed artifact set. Store a protected off-host copy of the OpenTofu state before teardown or machine migration. Each stack uses its own state. Run one operator at a time while using the local backend.

## Provision the Linux gateway

1. Check `virsh -c qemu:///system pool-list --all --details` and `virsh -c qemu:///system net-list --all`. Select an existing active directory-backed pool and an active NAT/DHCP uplink network. The example uses `images` and `default`.
2. As the **Linux lead on the physical Linux host**, download the Ubuntu amd64 cloud image and checksum list into the local media directory. The VMware guest uses a separate installer ISO.

   ```bash
   mkdir -p /var/tmp/hybrid-lab/media
   (
     set -e
     cd /var/tmp/hybrid-lab/media
     curl --fail --show-error --location --remote-name https://cloud-images.ubuntu.com/noble/current/noble-server-cloudimg-amd64.img
     curl --fail --show-error --location --remote-name https://cloud-images.ubuntu.com/noble/current/SHA256SUMS
     awk '$2 ~ /noble-server-cloudimg-amd64[.]img$/' SHA256SUMS > ubuntu-amd64.sha256
     sha256sum --check ubuntu-amd64.sha256
   )
   ```

   Expect `noble-server-cloudimg-amd64.img: OK`. Verify the signed checksum list with Canonical's published procedure before using newly downloaded media for a permanent build. Record the hash because the current image URL rolls forward. [Ubuntu cloud images](https://cloud-images.ubuntu.com/noble/current/) · [Ubuntu image verification](https://documentation.ubuntu.com/security/software-integrity/image-verification/)
3. Copy `infra/libvirt/lab.example.tfvars` to `lab.local/libvirt.local.tfvars`. Enter the pool, NAT uplink, exact absolute image path, and OpenSSH ed25519 public key. For the first run keep `talos_iso = null`. If running a disposable stack, give it a distinct `name_prefix` and `mac_group`.
4. Plan and apply the reviewed gateway-only plan. Expect six resources for a fresh stack. The isolated LAN has no libvirt DHCP or host address. The Ubuntu gateway receives the private LAN IP via cloud-init and a management IP from the NAT network.

   ```bash
   tofu -chdir=infra/libvirt init -input=false
   tofu -chdir=infra/libvirt plan -input=false \
     -state="$PWD/lab.local/libvirt.tfstate" \
     -var-file="$PWD/lab.local/libvirt.local.tfvars" \
     -out="$PWD/lab.local/libvirt.tfplan"
   tofu -chdir=infra/libvirt apply -state="$PWD/lab.local/libvirt.tfstate" "$PWD/lab.local/libvirt.tfplan"
   ```

5. Run the [gateway verification](verify.md), then continue with Phase 01. Download and verify the pinned Talos ISO from the **physical Linux host** as the **Linux lead**.

   ```bash
   (
     set -e
     cd /var/tmp/hybrid-lab/media
     curl --fail --show-error --location --remote-name https://github.com/siderolabs/talos/releases/download/v1.13.14/metal-amd64.iso
     curl --fail --show-error --location --output talos-sha256sum.txt https://github.com/siderolabs/talos/releases/download/v1.13.14/sha256sum.txt
     awk '$2 == "metal-amd64.iso"' talos-sha256sum.txt > talos-amd64.sha256
     sha256sum --check talos-amd64.sha256
   )
   ```

   Expect `metal-amd64.iso: OK`. After the storage gate passes, set `talos_iso = "/var/tmp/hybrid-lab/media/metal-amd64.iso"` in the local variables. Re-run the libvirt plan. It adds three control-plane and two worker definitions with the VMs powered off. Phase 04 assigns addresses, boots the guests, and installs Talos.

[libvirt domain resource](https://github.com/dmacvicar/terraform-provider-libvirt/blob/v0.9.9/docs/resources/domain.md) · [Talos release](https://github.com/siderolabs/talos/releases/tag/v1.13.14)

## Prepare and provision AWS Lightsail

1. Select the lab's AWS CLI profile and run `aws sts get-caller-identity` locally. For the lab profile configured with AWS console credentials, refresh an expired session with `aws login --profile homelab-aws`. [AWS CLI sign-in](https://docs.aws.amazon.com/cli/latest/userguide/cli-configure-sign-in.html) Agree on the region, zone, and bundle price before creating an instance. Copy `infra/aws/lab.example.tfvars` to `lab.local/aws.local.tfvars`.
2. On the **Linux controller**, replace `YOUR_LAB_PROFILE` and `YOUR_REGION` below. Obtain valid bundle and blueprint IDs for the selected region. Confirm the blueprint is Ubuntu 24.04 x86-64 and the bundle supports public IPv4. The smallest approved bundle can qualify routing. The full observability stack gets a separate capacity run.

   ```bash
   export AWS_PROFILE=YOUR_LAB_PROFILE
   export HYBRID_LAB_REGION=YOUR_REGION
   aws sts get-caller-identity
   aws lightsail get-regions --include-availability-zones --region "$HYBRID_LAB_REGION"
   aws lightsail get-blueprints --region "$HYBRID_LAB_REGION" --query 'blueprints[?isActive]'
   aws lightsail get-bundles --region "$HYBRID_LAB_REGION" --query 'bundles[?isActive]'
   ```

3. Enter the region, zone, selected IDs, single public operator `/32`, and a Lightsail-compatible OpenSSH RSA public key. Review the plan. Expect the `hybrid-lab-hub` instance, the imported `hybrid-lab-hub-ssh` key pair, and public ingress rules for UDP 51820 plus temporary operator-scoped TCP 22. Lightsail requires distinct names for the instance and the key pair.

   ```bash
   tofu -chdir=infra/aws init -input=false
   tofu -chdir=infra/aws plan -input=false \
     -state="$PWD/lab.local/aws.tfstate" \
     -var-file="$PWD/lab.local/aws.local.tfvars" \
     -out="$PWD/lab.local/aws.tfplan"
   tofu -chdir=infra/aws apply -state="$PWD/lab.local/aws.tfstate" "$PWD/lab.local/aws.tfplan"
   tofu -chdir=infra/aws output -state="$PWD/lab.local/aws.tfstate" -raw hub_public_ipv4
   ```

4. Verify public port states. Update the local Phase 01 inventory with the hub endpoint. After the private SSH path succeeds, set `bootstrap_ssh = false`, review the new plan, and apply it. The regular public firewall should then contain only the WireGuard UDP rule. Record the billed rate and teardown time.

[Lightsail regions](https://docs.aws.amazon.com/cli/latest/reference/lightsail/get-regions.html) · [Blueprints](https://docs.aws.amazon.com/cli/latest/reference/lightsail/get-blueprints.html) · [Bundles](https://docs.aws.amazon.com/cli/latest/reference/lightsail/get-bundles.html) · [AWS hub resource](https://github.com/hashicorp/terraform-provider-aws/blob/v6.75.0/website/docs/r/lightsail_instance.html.markdown) · [Lightsail key import](https://docs.aws.amazon.com/lightsail/2016-11-28/api-reference/API_ImportKeyPair.html)
