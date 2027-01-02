storage_pool   = "images"
uplink_network = "default"
ubuntu_image   = "/var/tmp/hybrid-lab/media/noble-server-cloudimg-amd64.img"
# Fill with the content of the operator's OpenSSH ed25519 public key file.
ssh_public_key = "REPLACE_WITH_PUBLIC_KEY"
# Optional for the permanent lab after verifying controller reboot recovery.
# guest_autostart = true
# Set an absolute verified Talos ISO path after the storage gate passes.
talos_iso = null
