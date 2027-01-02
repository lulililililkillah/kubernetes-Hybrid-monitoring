terraform {
  required_version = "= 1.13.14"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "6.75.0"
    }
  }
}

provider "aws" {
  region = var.region
}

variable "region" {
  type = string
}

variable "availability_zone" {
  type = string
}

variable "bundle_id" {
  type        = string
  description = "An active Linux public IPv4 bundle ID with a reviewed hourly quote."
}

variable "blueprint_id" {
  type        = string
  description = "The active Ubuntu 24.04 x86-64 Lightsail blueprint ID."
}

variable "ssh_public_key" {
  type        = string
  description = "The OpenSSH RSA public key to import into Lightsail."

  validation {
    condition     = can(regex("^ssh-rsa [A-Za-z0-9+/=]+( [^\r\n]*)?$", var.ssh_public_key))
    error_message = "Supply one OpenSSH RSA public key line."
  }
}

variable "admin_cidr" {
  type        = string
  description = "The provisioning operator's current public IPv4 /32."

  validation {
    condition     = can(cidrnetmask(var.admin_cidr)) && endswith(var.admin_cidr, "/32")
    error_message = "Bootstrap SSH requires one public IPv4 /32."
  }
}

variable "bootstrap_ssh" {
  type        = bool
  default     = true
  description = "Remove the public SSH rule after private management is verified."
}

resource "aws_lightsail_key_pair" "hub" {
  name       = "hybrid-lab-hub-ssh"
  public_key = var.ssh_public_key
}

resource "aws_lightsail_instance" "hub" {
  name              = "hybrid-lab-hub"
  availability_zone = var.availability_zone
  blueprint_id      = var.blueprint_id
  bundle_id         = var.bundle_id
  key_pair_name     = aws_lightsail_key_pair.hub.name
  ip_address_type   = "ipv4"

  user_data = <<-CLOUD
    #cloud-config
    ssh_pwauth: false
    disable_root: true
  CLOUD

  tags = {
    Project = "hybrid-kubernetes-lab"
  }
}

resource "aws_lightsail_instance_public_ports" "hub" {
  instance_name = aws_lightsail_instance.hub.name

  port_info {
    protocol  = "udp"
    from_port = 51820
    to_port   = 51820
    cidrs     = ["0.0.0.0/0"]
  }

  dynamic "port_info" {
    for_each = var.bootstrap_ssh ? [var.admin_cidr] : []
    content {
      protocol  = "tcp"
      from_port = 22
      to_port   = 22
      cidrs     = [port_info.value]
    }
  }
}

output "hub_public_ipv4" {
  value = aws_lightsail_instance.hub.public_ip_address
}
