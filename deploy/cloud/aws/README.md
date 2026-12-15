# AEGIS-OS on AWS EC2

This directory deploys one AEGIS Server or Enterprise instance from the
official FreeBSD cloud-init ZFS AMI.

Read `docs/CLOUD.md` first. The short honest version:

- FreeBSD VM: supported.
- AWS ECS, EKS, Fargate, Lambda: not supported for AEGIS-OS.
- Docker: not native. Use a Linux bhyve guest on the AEGIS host.

## What it creates

- One EC2 instance.
- One security group with **no inbound rules by default**.
- Optional SSH from one admin CIDR.
- Egress only to 443/tcp, 80/tcp, 53/tcp, 53/udp and 123/udp.
- Encrypted gp3 root volume.
- IMDSv2 required.
- Cloud-init that fetches the AEGIS bundle and checks SHA-256 before extract.

It does not create a VPC, subnet, NAT gateway, load balancer, database or
Cloudflare tunnel.

## 1. Build the bundle on FreeBSD

```sh
make build-rust
sh scripts/cloud-bundle.sh server 9.1.0 output
```

The script refuses to run on Linux. A Linux build has Linux binaries, and they
will not run on the FreeBSD AMI.

Publish `output/aegis-cloud-server-9.1.0.tar.gz` and its `.sha256` over HTTPS.

## 2. Set the variables

```sh
cd deploy/cloud/aws/terraform
export TF_VAR_admin_cidr="203.0.113.10/32"   # your admin network only
export TF_VAR_vpc_id="vpc-xxxxxxxx"
export TF_VAR_subnet_id="subnet-xxxxxxxx"
export TF_VAR_aegis_bundle_url="https://downloads.example.net/aegis-cloud-server-9.1.0.tar.gz"
export TF_VAR_aegis_bundle_sha256="$(awk '{print $1}' /secure/aegis-cloud-server-9.1.0.tar.gz.sha256)"
```

For an arm64 instance:

```sh
export TF_VAR_architecture="arm64"
export TF_VAR_instance_type="t4g.small"
```

## 3. Plan and apply

```sh
terraform init
terraform plan -out aegis.tfplan
terraform apply aegis.tfplan
```

Use a private subnet with a NAT gateway. Without egress the instance cannot
fetch the bundle or updates.

If you leave `admin_cidr` empty, the module creates no SSH rule. Use a VPN, a
bastion, or Cloudflare Tunnel. This is the secure default.

## 4. Verify

```sh
terraform output instance_id
aws ec2 describe-instances --instance-ids "$(terraform output -raw instance_id)" \
  --query 'Reservations[0].Instances[0].MetadataOptions'
```

On the instance:

```sh
cat /etc/aegis/cloud.conf
pfctl -s info
pfctl -sr | head
jls
aegis-core check
aegis-behavior check
```

From outside, scan every public address. Only declared ports may answer.

## 5. Destroy

```sh
terraform destroy
```

The root volume has `delete_on_termination = false` so a mistaken destroy does
not silently delete the only copy. Delete the volume separately after you
confirm you no longer need it.

## Status

The Terraform and cloud-init files are checked for required settings and
syntax by `scripts/aegis-v5-verify.sh`. No AWS account was used in this
repository. Runtime status is **NOT RUN**. See `docs/TEST_MATRIX.md`.
