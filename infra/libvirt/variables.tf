variable "storage_pool" {
  type        = string
  description = "An existing active, directory-backed libvirt pool."
}

variable "uplink_network" {
  type        = string
  default     = "default"
  description = "An existing NAT network with DHCP for the Ubuntu gateway."
}

variable "guest_autostart" {
  type        = bool
  default     = false
  description = "Opt in to host-boot autostart for this stack's gateway and Talos guests."
}

variable "name_prefix" {
  type    = string
  default = "hybrid-lab"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{0,20}$", var.name_prefix))
    error_message = "Use a short lowercase libvirt resource name prefix."
  }
}

variable "mac_group" {
  type        = string
  default     = "20"
  description = "One MAC-address octet reserved for this stack."

  validation {
    condition     = can(regex("^[0-9a-f]{2}$", var.mac_group))
    error_message = "Enter exactly two lowercase hexadecimal digits."
  }
}

variable "ubuntu_image" {
  type        = string
  description = "Absolute path to a checksum-verified Ubuntu 24.04 amd64 cloud QCOW2 image."

  validation {
    condition     = startswith(var.ubuntu_image, "/") && fileexists(var.ubuntu_image)
    error_message = "Select an existing Ubuntu cloud image by absolute path."
  }
}

variable "ssh_public_key" {
  type        = string
  description = "SSH public key for the gateway's labadmin account."

  validation {
    condition     = can(regex("^ssh-ed25519 [A-Za-z0-9+/=]+( [^\r\n]*)?$", var.ssh_public_key))
    error_message = "Use one OpenSSH ed25519 public key line."
  }
}

variable "lan_address" {
  type    = string
  default = "10.10.0.1/24"

  validation {
    condition     = can(cidrnetmask(var.lan_address)) && endswith(var.lan_address, "/24")
    error_message = "Enter an IPv4 LAN gateway address with a /24 prefix."
  }
}

variable "talos_iso" {
  type        = string
  default     = null
  description = "Verified Talos ISO absolute path. Null creates only the gateway."

  validation {
    condition     = var.talos_iso == null ? true : startswith(var.talos_iso, "/") && fileexists(var.talos_iso)
    error_message = "Select an existing Talos ISO by absolute path, or use null."
  }
}

variable "talos_nodes" {
  type = map(object({
    ram_mib  = number
    disk_gib = number
    host_id  = number
    role     = string
  }))
  default = {
    cp1     = { ram_mib = 3072, disk_gib = 24, host_id = 11, role = "controlplane" }
    cp2     = { ram_mib = 3072, disk_gib = 24, host_id = 12, role = "controlplane" }
    cp3     = { ram_mib = 3072, disk_gib = 24, host_id = 13, role = "controlplane" }
    worker1 = { ram_mib = 4096, disk_gib = 32, host_id = 21, role = "worker" }
    worker2 = { ram_mib = 4096, disk_gib = 32, host_id = 22, role = "worker" }
  }

  validation {
    condition = alltrue([for node in values(var.talos_nodes) :
      node.host_id >= 2 && node.host_id <= 253 && floor(node.host_id) == node.host_id &&
      contains(["controlplane", "worker"], node.role)
    ]) && length(distinct([for node in values(var.talos_nodes) : node.host_id])) == length(var.talos_nodes)
    error_message = "The nodes need unique LAN host IDs between 2 and 253 and valid Talos roles."
  }
}
