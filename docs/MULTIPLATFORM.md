# Piexed AEGIS Flavour Distro — Multi-Platform (v5)

Version: 9.1.0 · Release: v5 · Flavour: Apple · Base: FreeBSD 14-STABLE
Built and engineered by Piexed Inc Core Engineer.

One security core (v3 + v4). Four deployable profiles. No forked core.
Profiles differ only in the tool bundle, resource budget, and image format.

---

## 1. Profiles

| Profile | Target hardware | Arch | Idle RAM | Boot | Image |
|---|---|---|---|---|---|
| AEGIS-Pi | Raspberry Pi 4 / Pi 5 | ARM64 | < 300 MB | < 5 s | `.img` + U-Boot |
| AEGIS-Desktop | x86_64 / ARM64 laptop or desktop | amd64/arm64 | < 400 MB | < 4 s | `.iso` UEFI |
| AEGIS-Server | x86_64 / ARM64 server, VPS | amd64/arm64 | < 1 GB | < 8 s | `.iso` headless |
| AEGIS-Enterprise | x86_64 multi-node cluster | amd64 | < 2 GB per node | < 10 s | `.iso` + Ansible |

Budgets are build gates. If a profile exceeds its budget, the build fails.
The boot-chain and security daemons are identical on all four profiles.

### What each profile adds

- **Pi**: U-Boot verified boot, Pi OTP attestation, pf, Wazuh agent,
  CrowdSec, YARA + ClamAV, AIDE, osquery, no desktop by default.
- **Desktop**: full Shield GUI, FIDO2 login, TPM 2.0, IDS-only Suricata.
- **Server**: headless, Wazuh manager, Suricata IDS/IPS, web stack in jails,
  Cloudflare Tunnel.
- **Enterprise**: central Wazuh, Keycloak SSO, per-tenant jails + ZFS
  datasets, Ansible + Terraform, audit export to WORM.

---

## 2. Build commands

Run on FreeBSD 14 (or the CI FreeBSD VM). The Linux sandbox cannot build
FreeBSD images.

```sh
make aegis-pi
make aegis-desktop
make aegis-server
make aegis-enterprise
```

Direct form:

```sh
AEGIS_PROFILE=pi sh scripts/build-profile.sh pi 9.1.0
AEGIS_PROFILE=desktop sh scripts/build-profile.sh desktop 9.1.0
AEGIS_PROFILE=server sh scripts/build-profile.sh server 9.1.0
AEGIS_PROFILE=enterprise sh scripts/build-profile.sh enterprise 9.1.0
```

Windows/Mac hosts: use the GitHub Actions workflow `.github/workflows/v5.yml`
(runs a FreeBSD VM), or a FreeBSD VM under bhyve/QEMU/VMware.

### What the build does

1. Applies the small AEGIS kernel patch set.
2. Builds the kernel and world with `SOURCE_DATE_EPOCH` set (reproducible).
3. Builds packages with poudriere for the profile.
4. Installs the Rust daemons: `piexed-fw`, `aegis-core`, `aegis-crypt`,
   `aegis-behavior`.
5. Installs profile configs: pf, jails, Wazuh, CrowdSec, Suricata, YARA,
   ClamAV, AIDE, dtrace, audit.
6. Generates an SBOM and sha256 manifest.
7. Writes the image and signs it (cosign if `COSIGN_KEY` is set, otherwise
   `AEGIS_SIGNING_KEY` with openssl).
8. Checks reproducibility when `AEGIS_REPRO=1`.

---

## 3. AEGIS-Pi — full setup (Raspberry Pi 4 and Pi 5)

### 3.1 What you need

- Raspberry Pi 4 (2 GB+) or Pi 5 (4 GB+).
- microSD card 16 GB+ or USB SSD (recommended).
- A card reader.
- A signed AEGIS-Pi image (`output/aegis-os-pi-9.1.0.img`).
- Optional: UART/USB-TTL for the first boot, HDMI + keyboard.

### 3.2 Flash the image

Linux/macOS:

```sh
# Find the card (double-check the device name!)
diskutil list                      # macOS
lsblk                              # Linux

sudo dd if=output/aegis-os-pi-9.1.0.img of=/dev/rdiskN bs=4m   # macOS
sudo dd if=output/aegis-os-pi-9.1.0.img of=/dev/sdX bs=4M status=progress && sync
```

Windows: use Raspberry Pi Imager → "Use custom image".

### 3.3 Boot chain (signed)

```
Pi OTP (one-time programmable) -> U-Boot (signed) -> boot.scr (signed)
  -> kernel (signed) -> /etc/aegis/profile.conf -> AEGIS init -> services
```

- U-Boot is the verified bootloader. The Pi OTP holds the key hash.
- The kernel is signed with the release key. `boot.scr` checks the signature.
- Pi has no TPM 2.0. Attestation uses Pi OTP + U-Boot verified boot instead.
  This is documented honestly: Pi OTP proves the bootloader, not every
  firmware component.
- Enable UART only for debugging. Disable it in production:
  `sysrc -f /boot/msdos/config.txt` — set `enable_uart=0`.

### 3.4 First boot

1. Insert the card, connect Ethernet (Wi-Fi needs a profile edit), power on.
2. Boot to the console. The default admin user is `aegis`; the installer
   forces a password change on first login.
3. Run the profile setup (already applied by the image, re-run is safe):

```sh
sudo sh /usr/local/share/aegis/aegis-profile-setup.sh pi
```

4. Check the security stack:

```sh
pfctl -s info                 # pf running, default deny
jls                           # jails
service wazuh-agent status
cscli decisions list          # CrowdSec
freshclam --version
yara -v
aide --version
osqueryi "select * from processes limit 3;"
aegis-core check
aegis-behavior check
```

5. Attest the boot:

```sh
# Pi: OTP + U-Boot verified boot status
aegis-core attest-check
cat /etc/aegis/profile.conf
```

6. Network: SSH is rate-limited and key-only. Add your key first:

```sh
mkdir -p ~/.ssh && chmod 700 ~/.ssh
# paste your public key into ~/.ssh/authorized_keys
chmod 600 ~/.ssh/authorized_keys
```

### 3.5 Pi resource tuning

- Set the GPU memory split low: `gpu_mem=16` in `config.txt` (headless).
- Use `zfs_arc_max` at 96 MB for a 2 GB Pi.
- Disable Suricata on Pi (not in the Pi bundle). IDS runs on server only.
- For a Pi 5 with 8 GB, the content of `config/aegis-packages-pi.txt` can add
  `nginx` if you use it as a small web node.

### 3.6 24-hour soak (Pi ship gate)

```sh
# On the Pi: record memory, load, and service restarts for 24h.
while true; do
  date -u +%FT%TZ
  vmstat -H | head -1
  pfctl -s info | grep -E "State Table|Counters"
  jls
  sleep 300
done | tee /var/log/aegis/soak-24h.log
```

Pass criteria: no kernel panic, no unexpected service restart, memory stable
within 10%, no pf state-table exhaustion.

---

## 4. AEGIS-Desktop — full setup (x86_64 / ARM64)

### 4.1 Install

1. Write the ISO to USB (`dd` or Rufus/Etcher).
2. Boot UEFI. Secure Boot must be on; the image is signed.
3. Installer: choose ZFS + GELI encryption. Enter a strong passphrase.
4. First boot unlocks the disk with the passphrase or the TPM-sealed key.

### 4.2 Enroll FIDO2

```sh
# One key per user, plus one backup key.
pamu2fcfg -u "$USER" >> ~/.config/u2f_mappings
sudo install -m 0644 /usr/local/etc/pam.d/sudo.aegis /etc/pam.d/sudo
```

Test: `sudo -v` must ask for the key. Keep a recovery shell open the first
time. If the key is lost, use the recovery key printed at install.

### 4.3 Shield GUI checks

Open AEGIS Shield. All panels must work:

Dashboard, Threats, Firewall, Encryption, App Permissions, Network,
Integrity, Incident Log, Override Manager, Assume-Breach, Audited Root,
Attest, Code Integrity, Security Tools, Profiles, Compatibility, Cloudflare,
Team, MDM, Behavioral.

### 4.4 Desktop ship gate

- Boot < 4 s, idle RAM < 400 MB (`vmstat -H`, `top -b -n 1`).
- FIDO2 login works, and recovery works.
- Jail isolation: a jailed app cannot read `~/.ssh` (test with `ls` inside
  the jail).
- Legit workflows: browser, video, office suite, dev toolchain, games through
  the compatibility path. See `tests/legit-user-workflows.md`.

---

## 5. AEGIS-Server — full setup

### 5.1 Install

1. Boot the server ISO, choose headless install, ZFS mirror for two disks.
2. Set the management IP and admin networks in `/etc/pf.admins`.
3. Enable the Wazuh manager and web stack jails.

### 5.2 Web stack in jails

```sh
# One jail per service. Never run nginx or the app as root on the host.
service jail start webapp
jexec webapp service nginx status
```

Put PostgreSQL and Redis in their own jails with rctl caps. Open only the
ports used by the reverse proxy, and only on the jail vnet.

### 5.3 Cloudflare Tunnel

```sh
sh scripts/cloudflare-setup.sh
jls | grep cloudflared
tail -f /var/log/cloudflared/cloudflared.log
```

No public port is opened. The hostname mapping lives in
`config/cloudflare/cloudflared/config.yml`. The token comes from Vault.
See `docs/CLOUDFLARE.md`.

### 5.4 IDS/IPS

```sh
service suricata status
tail -f /var/log/suricata/eve.json
```

IDS is the default. IPS needs netmap and host NIC access; enable only after
testing in IDS mode for a week.

### 5.5 Server ship gate

- Headless boot, no GUI.
- Suricata alerts reach Wazuh.
- Cloudflare Tunnel up, direct 80/443 closed.
- 72-hour soak with red-team traffic. See `docs/TEST_MATRIX.md`.

---

## 6. AEGIS-Enterprise — full setup (multi-node)

### 6.1 Prepare nodes

Each node: server install, unique hostname, static IP, joined to the cluster
network. Put all node IPs in `/etc/pf.cluster`.

### 6.2 Deploy with Ansible

```sh
cd deploy/ansible
cp inventory.ini inventory.prod.ini    # edit IPs
ansible-playbook -i inventory.prod.ini site.yml
```

Roles: `aegis_base`, `aegis_deploy`, `aegis_harden`, `aegis_update`,
`aegis_audit`.

### 6.3 SSO (Keycloak)

```sh
# Inside the keycloak jail:
/opt/keycloak/bin/kc.sh import --file /opt/keycloak/conf/aegis-realm.json
```

Realm `aegis` has roles `user`, `operator`, `security-officer` and clients
`aegis-shield` (OIDC + PKCE) and `aegis-cli`. Connect FreeIPA/LDAP in the
realm's identity provider settings.

### 6.4 Tenants

```sh
sh scripts/tenant-create.sh acme 10.77.2.10
```

This creates an encrypted ZFS dataset, a jail with its own vnet, a
hash-chained audit log, a Wazuh agent group, and Keycloak group `acme`.
No tenant can see another tenant's data or logs.

### 6.5 Terraform

```sh
cd deploy/terraform/terraform-provider-aegis
go build ./...
cd examples && terraform init && terraform plan
```

Status: provider skeleton. It compiles and validates nodes/tenants/tunnels;
the API calls are Phase 2. Tokens come from Vault, never from state.

### 6.6 Enterprise ship gate

- Multi-node deploy through Ansible succeeds from clean hosts.
- Keycloak SSO login works for all three roles.
- Break-glass requires 2 approvers or FIDO2 + 20-character reason.
- Tenant isolation test: tenant A cannot read tenant B dataset, jail, or log.
- Central Wazuh receives all nodes; audit export to WORM succeeds.
- 7-day soak.

---

## 7. One codebase, four profiles

- Same kernel patch set, same Rust daemons, same pf model, same jails.
- Differences live in:
  - `config/pf/pf.conf.<profile>`
  - `config/aegis-packages-<profile>.txt`
  - `config/cloudflare/` (server/enterprise only)
  - `deploy/ansible/` (enterprise)
- Never fork the security core for a profile. If a profile needs a new
  control, add it to the core and gate it by profile.

---

## 8. Cloud deployment

AWS EC2 uses the official FreeBSD 14.5 cloud-init ZFS AMI (amd64 or arm64).
The Server and Enterprise profiles are the cloud profiles.

```sh
make build-rust                         # on FreeBSD
sh scripts/cloud-bundle.sh server 9.1.0 output
cd deploy/cloud/aws/terraform
terraform init && terraform plan && terraform apply
```

The module has no inbound rule by default, requires IMDSv2, encrypts the root
volume, and passes a pinned SHA-256 to cloud-init. Cloud-init checks the hash
before it extracts the bundle. See `docs/CLOUD.md` for AWS, Azure, GCP,
OpenStack/Proxmox and the exact Docker limit.

- AWS ECS, EKS, Fargate, Lambda and Cloud Run cannot host AEGIS-OS.
- Docker and Podman are not native. Use a Linux bhyve guest.
- No cloud account was used to test this repository. Runtime status: NOT RUN.

---

## 9. Honest limits

See `docs/LIMITS.md`. Summary for multi-platform:

- Pi has no TPM. OTP + U-Boot is weaker than TPM 2.0 measured boot.
- Hardware backdoors and firmware implants below the OS are not fully
  detectable on any profile.
- Supply-chain compromise is reduced, not eliminated, by reproducible builds
  and sigstore.
- Cold-boot and DMA attacks need memory encryption and physical controls.
- No native Android or iOS apps. Devices are managed through MDM.
- No Docker/Podman. Use bhyve VMs and jails; see `docs/COMPAT_MATRIX.md` and
  `docs/CLOUD.md`.
- No TPM measured boot on a standard EC2 instance. The cloud limit is stated,
  not hidden.
