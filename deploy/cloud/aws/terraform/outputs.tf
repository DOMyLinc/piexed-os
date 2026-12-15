output "instance_id" {
  value       = aws_instance.aegis.id
  description = "EC2 instance ID."
}

output "private_ip" {
  value       = aws_instance.aegis.private_ip
  description = "Private IPv4 address."
}

output "public_ip" {
  value       = aws_instance.aegis.public_ip
  description = "Public IPv4 address, empty when assign_public_ip is false."
}

output "ami_id" {
  value       = data.aws_ssm_parameter.freebsd_ami.value
  description = "Official FreeBSD AMI used for the instance."
}

output "security_group_id" {
  value       = aws_security_group.aegis.id
  description = "Security group with no inbound rule unless admin_cidr is set."
}

output "aegis_bundle_sha256" {
  value       = var.aegis_bundle_sha256
  description = "Bundle digest checked by cloud-init."
}

output "profile" {
  value       = var.profile
  description = "AEGIS profile applied on first boot."
}
