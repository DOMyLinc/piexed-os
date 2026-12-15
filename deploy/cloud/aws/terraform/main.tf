# AEGIS-OS — AWS EC2 (Terraform)
#
# One FreeBSD instance from the official FreeBSD cloud-init ZFS AMI.
# No inbound rule by default. No secrets in user data.
# The AEGIS bundle is fetched and SHA-256 checked by cloud-init.

terraform {
  required_version = ">= 1.6.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

locals {
  name = "${var.instance_name}-${var.profile}"
  tags = merge(var.tags, {
    Name        = local.name
    Application = "AEGIS-OS"
    Profile     = var.profile
    ManagedBy   = "terraform"
  })
}

# Official FreeBSD AMI lookup. Do not hard-code a regional AMI ID.
data "aws_ssm_parameter" "freebsd_ami" {
  name = "/aws/service/freebsd/${var.architecture}/cloud-init/zfs/${var.freebsd_release}/RELEASE"
}

resource "aws_security_group" "aegis" {
  name_prefix = "${local.name}-"
  description = "AEGIS ${var.profile}: default deny inbound"
  vpc_id      = var.vpc_id

  tags = local.tags

  lifecycle {
    create_before_destroy = true
  }
}

# Optional key-only SSH from one admin CIDR. Empty admin_cidr = no SSH rule.
resource "aws_vpc_security_group_ingress_rule" "ssh" {
  count = var.admin_cidr == "" ? 0 : 1

  security_group_id = aws_security_group.aegis.id
  description       = "Admin SSH, key only"
  cidr_ipv4         = var.admin_cidr
  ip_protocol       = "tcp"
  from_port         = 22
  to_port           = 22
}

locals {
  egress_rules = {
    https   = { port = 443, protocol = "tcp", description = "HTTPS: packages, AEGIS updates, Cloudflare" }
    http    = { port = 80, protocol = "tcp", description = "HTTP: certificate and package mirrors" }
    dns_tcp = { port = 53, protocol = "tcp", description = "DNS over TCP" }
    dns_udp = { port = 53, protocol = "udp", description = "DNS over UDP" }
    ntp     = { port = 123, protocol = "udp", description = "NTP" }
  }
}

resource "aws_vpc_security_group_egress_rule" "aegis" {
  for_each = local.egress_rules

  security_group_id = aws_security_group.aegis.id
  description       = each.value.description
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = each.value.protocol
  from_port         = each.value.port
  to_port           = each.value.port
}

resource "aws_instance" "aegis" {
  ami                         = data.aws_ssm_parameter.freebsd_ami.value
  instance_type               = var.instance_type
  subnet_id                   = var.subnet_id
  vpc_security_group_ids      = [aws_security_group.aegis.id]
  key_name                    = var.key_name != "" ? var.key_name : null
  associate_public_ip_address = var.assign_public_ip
  monitoring                  = true
  ebs_optimized               = true
  source_dest_check           = true

  disable_api_termination              = var.enable_termination_protection
  instance_initiated_shutdown_behavior = "stop"

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
    instance_metadata_tags      = "enabled"
  }

  root_block_device {
    volume_type           = "gp3"
    volume_size           = var.root_volume_gb
    encrypted             = true
    kms_key_id            = var.kms_key_arn
    delete_on_termination = false
  }

  user_data = templatefile("${path.module}/cloud-init.yaml.tftpl", {
    hostname      = local.name
    profile       = var.profile
    aws_region    = var.aws_region
    bundle_url    = var.aegis_bundle_url
    bundle_sha256 = var.aegis_bundle_sha256
  })
  user_data_replace_on_change = true

  tags = local.tags
}
