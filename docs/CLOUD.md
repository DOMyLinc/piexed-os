# AEGIS-OS — Cloud and Containers (honest)

Version 9.1.0 · Release v5 · Base: FreeBSD 14-STABLE
Built and engineered by Piexed Inc Core Engineer.

This guide states where AEGIS-OS runs in cloud infrastructure, how it gets
there, and where it does not run. It does not claim "works everywhere" or
"flawless". A claim is true only after the test ran.

---

## 0. Short answer

- AEGIS-OS runs on a **FreeBSD virtual machine**. AWS EC2 supports this with
  official FreeBSD AMIs.
- AEGIS-OS does **not** run as a Docker container. A Docker image needs a Linux
  kernel. AEGIS-OS has a FreeBSD kernel.
- AEGIS-OS is **not** a native Docker or Podman host. Docker workloads run in
  a Linux bhyve guest on the Server or Enterprise profile.
- AWS ECS, EKS, Fargate, Lambda, Google Cloud Run and similar managed
  container services cannot host AEGIS-OS. They require a Linux kernel.
- Cloudflare Tunnel, Access and WAF work at the edge in front of an AEGIS
  Server or Enterprise instance. They do not change the OS kernel.

The secure default is: **FreeBSD VM first, jails for isolation, bhyve for a
Linux guest, and no unverified compatibility claim.**

---

## 1. Cloud support matrix

| Platform | AEGIS host | How | Status |
|---|---|---|---|
| AWS EC2 amd64 | Yes | Official FreeBSD 14.5 AMI with ZFS and cloud-init | CONFIG (not run) |
| AWS EC2 arm64 | Yes | Official FreeBSD 14.5 arm64 AMI | CONFIG (not run) |
| AWS ECS / EKS / Fargate / Lambda | **No** | Needs Linux kernel | Not supported |
| Azure Virtual Machines | Expected | FreeBSD Foundation Marketplace image | NOT RUN |
| Google Compute Engine | Expected | FreeBSD images in `freebsd-org-cloud-dev` | NOT RUN |
| Alibaba Cloud ECS | Expected | FreeBSD image from Alibaba Cloud | NOT RUN |
| OpenStack / Proxmox / KVM | Expected | FreeBSD qcow2 or raw image | NOT RUN |
| VMware ESXi | Expected | FreeBSD VM | NOT RUN |
| Hetzner / DigitalOcean / Linode / OCI | Maybe | Only if the provider offers FreeBSD or custom images | NOT RUN |
| Cloudflare edge | Yes | Tunnel, Access, WAF, DNS, WARP | NOT RUN (needs account) |
| Docker / Podman host | **No native** | Linux bhyve guest | NOT RUN |
| Kubernetes node | **No** | AEGIS is not a Linux node OS | Not supported |

"Expected" means the provider publishes a FreeBSD image or accepts a FreeBSD
custom image. It does not mean AEGIS-OS was booted there. Only a run with
evidence changes the status to PASS.

---

## 2. AWS EC2

### 2.1 Image source

Do not hard-code an AMI ID. AMI IDs differ by region and change with every
release. AWS publishes the official FreeBSD AMIs in SSM Parameter Store.

For FreeBSD 14.5, amd64, ZFS root, with cloud-init:

```sh
aws ssm get-parameter \
  --name /aws/service/freebsd/amd64/cloud-init/zfs/14.5/RELEASE \
  --query Parameter.Value --output text
```

For arm64:

```sh
aws ssm get-parameter \
  --name /aws/service/freebsd/arm64/cloud-init/zfs/14.5/RELEASE \
  --query Parameter.Value --output text
```

The AEGIS Terraform module reads that parameter. It does not store an AMI ID
in the repository.

### 2.2 Why this image

- FreeBSD kernel and userland, so the AEGIS security core is valid.
- ZFS root, so snapshots and rollback work.
- cloud-init, so first boot is reproducible.
- Official FreeBSD build, so the supply chain is known.

The base image is stock FreeBSD. It is not AEGIS until the signed AEGIS bundle
is applied. The cloud-init script does that on first boot.

### 2.3 Deployment shape

```
Route 53 / Cloudflare DNS
        |
   Cloudflare edge (optional)
        |
   Cloudflare Tunnel (no open inbound port)
        |
+--------------------------------------+
| EC2 instance                         |
|  FreeBSD 14.5 + AEGIS Server profile |
|  pf default deny                     |
|  jails: nginx, app, db, cloudflared  |
|  Wazuh agent, Suricata, CrowdSec     |
|  EBS root: encrypted                 |
|  IMDSv2 required                     |
+--------------------------------------+
        |
   Private subnet + NAT gateway for updates only
```

The Terraform module creates:

- one EC2 instance,
- one security group with **no inbound rule by default**,
- optional SSH from one admin CIDR,
- egress only to HTTPS, HTTP, DNS and NTP,
- encrypted gp3 root volume,
- IMDSv2 required,
- termination protection on by default,
- cloud-init that fetches a release bundle and checks its SHA-256.

It does not create a VPC, NAT gateway, load balancer, RDS database or
Cloudflare tunnel. Those are environment choices. Use your existing network.

### 2.4 Build and deploy

The AEGIS bundle must be built on FreeBSD. A Linux build produces Linux
binaries and is not valid for this image.

On a FreeBSD 14 build host:

```sh
make build-rust
sh scripts/cloud-bundle.sh server 9.1.0 output
sha256 -q output/aegis-cloud-server-9.1.0.tar.gz
```

Publish the `.tar.gz` over HTTPS. Keep the SHA-256 value.

Then:

```sh
cd deploy/cloud/aws/terraform
export TF_VAR_admin_cidr="203.0.113.10/32"
export TF_VAR_vpc_id="vpc-..."
export TF_VAR_subnet_id="subnet-..."
export TF_VAR_aegis_bundle_url="https://downloads.example.net/aegis-cloud-server-9.1.0.tar.gz"
export TF_VAR_aegis_bundle_sha256="<64 hex characters>"
terraform init
terraform plan
terraform apply
```

If you do not set `admin_cidr`, the module creates no SSH rule. Use a VPN, a
bastion, or Cloudflare Tunnel for management. Do not open SSH to the internet
to "make it work".

### 2.5 What the instance does on first boot

1. FreeBSD cloud-init creates the default user from the AWS key pair.
2. cloud-init writes a small root-only bootstrap script.
3. The script fetches the AEGIS bundle into a temporary file.
4. The script checks the bundle SHA-256 before it extracts anything.
5. The script extracts to `/usr/local/share/aegis-cloud`.
6. The script checks that the four Rust binaries exist and are executable.
7. The script installs the binaries to `/usr/local/bin`.
8. The script runs `aegis-profile-setup.sh <profile>`.
9. pf, jails, Wazuh, CrowdSec, Suricata and the profile services start.
10. The script writes `/etc/aegis/cloud.conf` with provider, region, profile
    and bundle hash.

If any check fails, the script exits non-zero and leaves the system in the
stock FreeBSD state. It does not start a half-configured security stack.

### 2.6 Verify after boot

```sh
uname -a
cat /etc/aegis/cloud.conf
pfctl -s info
pfctl -sr | head
jls
service wazuh-agent status
aegis-core check
aegis-behavior check
```

From outside, scan the public address. Only declared ports may answer. With
Cloudflare Tunnel, ports 80 and 443 must be closed at the security group.

### 2.7 Limits on AWS

- AWS controls the hypervisor, network and physical host. AEGIS cannot protect
  below the VM boundary.
- Nitro is not a TPM. TPM measured boot is not available on a standard EC2
  instance. AEGIS Attest reports the hardware limit; it does not fake a TPM.
- EBS encryption protects the volume at rest. AEGIS ZFS encryption can be added
  above it, but it is not the same trust boundary.
- The AWS account is part of your trust boundary. A compromised account can
  stop, snapshot or replace the instance.
- IMDSv1 is disabled. Do not enable it for old tooling. Fix the tooling.
- AWS Systems Manager Agent is not assumed. Management is SSH from an admin
  CIDR, a VPN, or Cloudflare Tunnel.

---

## 3. Other clouds

### 3.1 Azure

Use a FreeBSD Foundation Marketplace image. Confirm the current publisher and
offer with:

```sh
az vm image list --publisher thefreebsdfoundation --all --output table
```

Then apply the same AEGIS bundle and cloud-init logic. Azure-specific agents
are not required for AEGIS. Status in this repository: NOT RUN.

### 3.2 Google Cloud

FreeBSD images are published in the `freebsd-org-cloud-dev` project:

```sh
gcloud compute images list \
  --project freebsd-org-cloud-dev --no-standard-images
```

Use a custom image only after you test boot, virtio network and disk. Status:
NOT RUN.

### 3.3 Alibaba Cloud

Alibaba Cloud lists FreeBSD images for ECS. Confirm the current image ID in the
console. Status: NOT RUN.

### 3.4 Private cloud

For OpenStack, Proxmox, KVM, VMware or a FreeBSD VPS:

1. Build the AEGIS image on FreeBSD.
2. Convert to qcow2 or raw if the platform needs it.
3. Attach cloud-init or run the bundle by hand.
4. Set pf to default deny before the instance gets a public address.
5. Test console access before you disable password login.

No provider-specific agent is required. No provider-specific agent is trusted
to enforce AEGIS policy.

---

## 4. Cloud-init rules

- User data is not a secret store. It is visible to the instance and often to
  the cloud account. Never put a private key or API token in user data.
- The bundle URL must be HTTPS.
- The bundle SHA-256 must be pinned in Terraform. Do not fetch a "latest" file
  and trust it without a hash.
- Use an immutable release URL. A mutable `latest` URL defeats the hash check
  when the old artifact is replaced.
- The first boot must fail closed. A failed bundle check must not leave sshd or
  a web service open.
- Cloud-init runs once. Re-running it is not the update path. Updates use the
  signed AEGIS OTA path.

---

## 5. Docker, Podman and OCI

### 5.1 The honest statement

Docker and Podman need Linux kernel features: namespaces, cgroups v2 and
overlayfs. FreeBSD does not provide those interfaces. AEGIS-OS therefore does
not run Docker or Podman natively. It is not a Docker host. It cannot be built
as a Docker image, because a Docker image shares the host Linux kernel.

This is a hard technical limit, not a missing package. Do not install a Linux
`docker` package on FreeBSD and expect it to work.

### 5.2 Supported pattern: Linux guest

Use bhyve on the Server or Enterprise profile:

```sh
pkg install -y vm-bhyve grub2-bhyve
vm init
vm switch create public
vm switch add public em0
```

Create a Linux guest with its own disk, its own vnet and cloud-init. Run Docker
inside that guest. Keep these rules:

1. The guest gets its own bridge and IP. Do not share the host network stack.
2. Give the guest 2 GB RAM or more. Do not run it on the Pi profile.
3. Mount no host path into the guest by default. Use a dedicated ZFS dataset
   and export only one directory if the workload needs it.
4. Do not pass the host root disk, `/dev`, or the host network device into the
   guest.
5. Keep pf rules on the host. The guest does not own the host firewall.
6. Treat the guest as a separate security domain. A kernel bug in the Linux
   guest is not contained by Capsicum on the FreeBSD host.
7. Back up the guest disk with ZFS snapshots. Do not back up a running database
   by copying its files.

The guest is a Linux VM, not AEGIS-OS. Say that in your design document.

### 5.3 AWS containers

- **ECS, EKS, Fargate, Lambda:** no AEGIS-OS. Use a Linux image or a Linux
  managed service. AEGIS can protect a FreeBSD EC2 instance, not a managed
  Linux container host.
- **EC2 running Docker:** Docker runs on a Linux EC2 instance, not on AEGIS.
- **AEGIS Server on EC2 + Docker on a separate Linux host:** valid. Connect
  them with a private network or Cloudflare Tunnel. AEGIS does not become the
  container host.
- **EKS with AEGIS as a node:** not supported. AEGIS is not a Linux node OS.

If the requirement is "the app must run in Docker on AWS", the correct answer
is a Linux runtime for that app. AEGIS can provide the hardened management,
edge and monitoring layer around it. It cannot replace the Linux kernel the
container needs.

### 5.4 Migration from Docker

A container is a process tree plus isolation. A FreeBSD jail provides the same
isolation with native tools. See `docs/COMPAT_MATRIX.md` section 5 for the
container-to-jail migration steps.

---

## 6. Cloudflare edge

Cloudflare works with AEGIS Server and Enterprise:

- cloudflared runs in its own jail.
- The tunnel makes outbound connections only. No inbound port is opened.
- Access policies protect the hostname.
- WAF rules sit at the edge.
- The token is read from Vault, not from a file in the repository.
- The Shield Cloudflare panel shows tunnel status.

See `docs/CLOUDFLARE.md`. Edge protection does not replace host firewalling,
jails or AEGIS Core.

---

## 7. Security controls on a cloud image

| Control | AWS implementation | Limit |
|---|---|---|
| No public admin port | No SSH ingress by default | A misconfigured security group can open it |
| Network default deny | pf rules from the profile | The cloud edge also filters |
| Disk encryption | EBS encryption + optional ZFS encryption | Cloud account can snapshot the disk |
| Boot integrity | FreeBSD image + signed AEGIS bundle | No TPM on standard EC2 |
| Instance metadata | IMDSv2 required | A root process on the instance can still read it |
| Audit | hash-chained local log + Wazuh export | Cloud account can delete the instance |
| Secrets | Vault, no secrets in user data | Vault unseal is an operational risk |
| Updates | signed bundle + pkg signatures | Upstream compromise remains a limit |

---

## 8. Test status

Configuration checks that run in this repository:

| Check | Status |
|---|---|
| AWS Terraform files parse as text and use SSM AMI lookup | CONFIG |
| cloud-init checks SHA-256 before extract | CONFIG |
| bundle script syntax | PASS |
| bootstrap script syntax | PASS |
| support matrix states no native Docker | PASS |
| image boots on EC2 | NOT RUN |
| cloud-init applies the bundle | NOT RUN |
| security group has no inbound by default | NOT RUN (needs AWS account) |
| EBS encryption and IMDSv2 | NOT RUN (needs AWS account) |
| ARM64 EC2 boot | NOT RUN |
| Docker in bhyve guest | NOT RUN |
| Cloudflare Tunnel from EC2 | NOT RUN (needs Cloudflare account) |

Do not change a NOT RUN row to PASS without an evidence file.

---

## 9. Cloud limits

These add to `docs/LIMITS.md`:

- **Provider control plane.** The cloud account can stop, copy or replace the
  VM. AEGIS cannot defend against the provider or a stolen account.
- **No TPM on standard EC2.** Measured boot and sealed secrets need hardware
  that exposes a TPM. AEGIS Attest reports this limit.
- **No native containers.** Docker, Podman, ECS, EKS, Fargate and Cloud Run
  need Linux. Use a Linux guest or a Linux service.
- **No "all clouds" promise.** Each provider and image must pass its own boot,
  network and storage tests.
- **Network egress.** A private subnet needs a NAT gateway for updates. Without
  it, updates fail. Plan for this.
- **Cloud-init is first boot only.** It is not a configuration manager and it
  is not a secure update channel.
- **Cloud metadata.** IMDSv2 is required. The metadata endpoint is still
  reachable from the instance and must not hold secrets.

---

## 10. Evidence to collect

For a cloud release, attach:

```sh
uname -a
cat /etc/aegis/cloud.conf
pfctl -s info
pfctl -sr
jls
service -e
aegis-core check
aegis-behavior check
sha256 -q /var/db/aegis/cloud-bundle.tar.gz
```

Also attach:

- security group JSON from `aws ec2 describe-security-groups`,
- instance metadata options from `aws ec2 describe-instances`,
- EBS encryption state,
- external port scan output,
- Cloudflare tunnel status if used,
- boot time and idle memory for the profile.

If the evidence is missing, the claim is missing.
