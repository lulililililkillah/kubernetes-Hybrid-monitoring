terraform {
  required_version = "= 1.13.14"

  required_providers {
    libvirt = {
      source  = "dmacvicar/libvirt"
      version = "0.9.9"
    }
  }
}

provider "libvirt" {
  uri = "qemu:///system"
}

locals {
  gateway_name = "${var.name_prefix}-gateway"
  uplink_mac   = format("52:54:00:%s:01:01", var.mac_group)
  lan_mac      = format("52:54:00:%s:02:01", var.mac_group)
  nodes        = var.talos_iso == null ? {} : var.talos_nodes
  node_inventory = {
    for name, node in local.nodes : name => {
      name    = "${var.name_prefix}-${name}"
      address = cidrhost(var.lan_address, node.host_id)
      mac     = format("52:54:00:%s:03:%02x", var.mac_group, node.host_id)
      role    = node.role
    }
  }
}

# During Talos maintenance boot, DHCP provisions only the known VM MAC addresses.
# The installed machines switch to static addressing via the Ubuntu gateway.
resource "libvirt_network" "lan" {
  name      = "${var.name_prefix}-lan"
  autostart = true
  dns       = length(local.nodes) == 0 ? null : { enable = "no" }

  ips = length(local.nodes) == 0 ? null : [{
    address = cidrhost(var.lan_address, 254)
    prefix  = 24
    dhcp    = { hosts = [for node in local.node_inventory : { mac = node.mac, ip = node.address }] }
  }]

  lifecycle {
    precondition {
      condition     = split("/", var.lan_address)[0] == cidrhost(var.lan_address, 1)
      error_message = "Allocate the first usable IP of the /24 to the gateway."
    }
  }
}

resource "libvirt_volume" "ubuntu" {
  name = "${local.gateway_name}-base.qcow2"
  pool = var.storage_pool

  target = { format = { type = "qcow2" } }
  create = { content = { url = var.ubuntu_image } }
}

resource "libvirt_volume" "gateway" {
  name          = "${local.gateway_name}.qcow2"
  pool          = var.storage_pool
  capacity      = 8
  capacity_unit = "GiB"
  allocation    = 0

  target = { format = { type = "qcow2" } }
  backing_store = {
    path   = libvirt_volume.ubuntu.path
    format = { type = "qcow2" }
  }
}

resource "libvirt_cloudinit_disk" "gateway" {
  name = local.gateway_name
  meta_data = yamlencode({
    instance-id    = local.gateway_name
    local-hostname = local.gateway_name
  })
  user_data = "#cloud-config\n${yamlencode({
    disable_root = true
    ssh_pwauth   = false
    users = [{
      name                = "labadmin"
      groups              = ["sudo"]
      shell               = "/bin/bash"
      sudo                = "ALL=(ALL) NOPASSWD:ALL"
      ssh_authorized_keys = [var.ssh_public_key]
    }]
  })}"
  network_config = yamlencode({
    version = 2
    ethernets = {
      uplink = {
        match    = { macaddress = local.uplink_mac }
        set-name = "labwan0"
        dhcp4    = true
      }
      private = {
        match     = { macaddress = local.lan_mac }
        set-name  = "lablan0"
        addresses = [var.lan_address]
        dhcp4     = false
      }
    }
  })
}

resource "libvirt_volume" "gateway_seed" {
  name   = "${local.gateway_name}-seed.iso"
  pool   = var.storage_pool
  target = { format = { type = "iso" } }
  create = { content = { url = libvirt_cloudinit_disk.gateway.path } }
}

resource "libvirt_domain" "gateway" {
  name        = local.gateway_name
  type        = "kvm"
  memory      = 1024
  memory_unit = "MiB"
  vcpu        = 2
  running     = true
  autostart   = var.guest_autostart
  cpu         = { mode = "host-passthrough" }
  features    = { acpi = true }

  os = {
    type         = "hvm"
    type_arch    = "x86_64"
    boot_devices = [{ dev = "hd" }]
  }

  devices = {
    disks = [
      {
        device = "disk"
        driver = { type = "qcow2" }
        source = { file = { file = libvirt_volume.gateway.path } }
        target = { dev = "vda", bus = "virtio" }
      },
      {
        device = "cdrom"
        driver = { type = "raw" }
        source = { file = { file = libvirt_volume.gateway_seed.path } }
        target = { dev = "sda", bus = "sata" }
      }
    ]
    interfaces = [
      {
        mac    = { address = local.uplink_mac }
        model  = { type = "virtio" }
        source = { network = { network = var.uplink_network } }
      },
      {
        mac    = { address = local.lan_mac }
        model  = { type = "virtio" }
        source = { network = { network = libvirt_network.lan.name } }
      }
    ]
    graphics = [{ vnc = { auto_port = true, listen = "127.0.0.1" } }]
  }
}

resource "libvirt_volume" "talos_iso" {
  count = var.talos_iso == null ? 0 : 1
  name  = "${var.name_prefix}-talos.iso"
  pool  = var.storage_pool

  target = { format = { type = "iso" } }
  create = { content = { url = var.talos_iso } }
}

resource "libvirt_volume" "talos" {
  for_each = local.nodes

  name          = "${var.name_prefix}-${each.key}.qcow2"
  pool          = var.storage_pool
  capacity      = each.value.disk_gib
  capacity_unit = "GiB"
  allocation    = 0
  target        = { format = { type = "qcow2" } }
}

resource "libvirt_domain" "talos" {
  for_each = local.nodes

  name        = "${var.name_prefix}-${each.key}"
  type        = "kvm"
  vcpu        = 2
  memory      = each.value.ram_mib
  memory_unit = "MiB"
  running     = false
  autostart   = var.guest_autostart
  cpu         = { mode = "host-passthrough" }
  features    = { acpi = true, apic = {} }

  lifecycle {
    ignore_changes = [running]
  }

  os = {
    type         = "hvm"
    type_arch    = "x86_64"
    type_machine = "q35"
    boot_devices = [{ dev = "hd" }, { dev = "cdrom" }]
  }

  devices = {
    disks = [
      {
        device = "disk"
        driver = { type = "qcow2" }
        source = { file = { file = libvirt_volume.talos[each.key].path } }
        target = { dev = "vda", bus = "virtio" }
      },
      {
        device = "cdrom"
        driver = { type = "raw" }
        source = { file = { file = libvirt_volume.talos_iso[0].path } }
        target = { dev = "sda", bus = "sata" }
      }
    ]
    interfaces = [{
      mac    = { address = local.node_inventory[each.key].mac }
      model  = { type = "virtio" }
      source = { network = { network = libvirt_network.lan.name } }
    }]
    graphics = [{ vnc = { auto_port = true, listen = "127.0.0.1" } }]
  }
}

output "gateway_name" {
  value = libvirt_domain.gateway.name
}

output "gateway_uplink_mac" {
  value = local.uplink_mac
}

output "lan_network" {
  value = libvirt_network.lan.name
}

output "talos_nodes" {
  value = local.node_inventory
}
