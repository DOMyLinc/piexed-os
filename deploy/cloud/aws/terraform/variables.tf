variable "aws_region" {
  description = "AWS region for the instance and the regional FreeBSD AMI lookup."
  type        = string
  default     = "us-east-1"
}

variable "profile" {
  description = "AEGIS profile: server or enterprise are the normal cloud choices."
  type        = string
  default     = "server"

  validation {
    condition     = contains(["server", "enterprise"], var.profile)
    error_message = "Cloud instances use the server or enterprise profile."
  }
}

variable "architecture" {
  description = "FreeBSD AMI architecture: amd64 or arm64. Match the instance type."
  type        = string
  default     = "amd64"

  validation {
    condition     = contains(["amd64", "arm64"], var.architecture)
    error_message = "architecture must be amd64 or arm64."
  }
}

variable "freebsd_release" {
  description = "FreeBSD release with official cloud-init ZFS AMIs."
  type        = string
  default     = "14.5"
}

variable "instance_name" {
  description = "Base name for the instance and its tags."
  type        = string
  default     = "aegis"
}

variable "instance_type" {
  description = "EC2 instance type. Use t4g/m6g/... for arm64; t3/m6i/... for amd64."
  type        = string
  default     = "t3.small"
}

variable "vpc_id" {
  description = "Existing VPC ID. The module does not create a VPC."
  type        = string
}

variable "subnet_id" {
  description = "Existing subnet ID. Use a private subnet with NAT for updates."
  type        = string
}

variable "admin_cidr" {
  description = "One CIDR allowed to SSH. Empty string means no SSH ingress."
  type        = string
  default     = ""

  validation {
    condition     = var.admin_cidr == "" || can(cidrhost(var.admin_cidr, 0))
    error_message = "admin_cidr must be empty or a valid CIDR such as 203.0.113.10/32."
  }
}

variable "key_name" {
  description = "Existing EC2 key pair name. Empty string means no key."
  type        = string
  default     = ""
}

variable "assign_public_ip" {
  description = "Assign a public IPv4. Default false; use a private subnet and NAT."
  type        = bool
  default     = false
}

variable "root_volume_gb" {
  description = "Encrypted gp3 root volume size in GiB."
  type        = number
  default     = 30
}

variable "kms_key_arn" {
  description = "Optional KMS key ARN for the EBS root volume. Null uses the AWS managed key."
  type        = string
  default     = null
}

variable "enable_termination_protection" {
  description = "Block accidental instance termination."
  type        = bool
  default     = true
}

variable "aegis_bundle_url" {
  description = "HTTPS URL of a FreeBSD-built AEGIS cloud bundle."
  type        = string

  validation {
    condition     = can(regex("^https://", var.aegis_bundle_url))
    error_message = "aegis_bundle_url must use HTTPS."
  }
}

variable "aegis_bundle_sha256" {
  description = "SHA-256 (64 lowercase hex characters) of the bundle."
  type        = string

  validation {
    condition     = can(regex("^[0-9a-f]{64}$", var.aegis_bundle_sha256))
    error_message = "aegis_bundle_sha256 must be 64 lowercase hex characters."
  }
}

variable "tags" {
  description = "Extra tags for all resources."
  type        = map(string)
  default     = {}
}
