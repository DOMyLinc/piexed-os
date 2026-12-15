# AEGIS-OS Build Guide (v5)

Version 9.1.0 · Release v5 · Apple flavour · FreeBSD 14-STABLE base.
Built and engineered by Piexed Inc Core Engineer.

---

## 1. Prerequisites

- FreeBSD 14-STABLE host or VM (bhyve/QEMU/VMware). Linux cannot build the
  FreeBSD image.
- Rust stable (`rustup`), Python 3, Node.js (preview checks), OpenSSL.
- poudriere, makefs, mkimg, git, pkg.
- Optional: cosign for sigstore signing, age for audit export, Go for the
  Terraform provider.

---

## 2. One base, four profiles

```sh
make aegis-pi           # ARM64 .img, U-Boot, Pi OTP attestation
make aegis-desktop      # amd64/arm64 .iso, UEFI, Shield GUI
make aegis-server       # headless .iso, Wazuh manager, Suricata
make aegis-enterprise   # cluster .iso, Ansible, Keycloak, tenants
```

Equivalent:

```sh
AEGIS_PROFILE=pi sh scripts/build-profile.sh pi 9.1.0
```

`scripts/build-profile.sh` validates the profile configs, then calls
`scripts/build-freebsd.sh`.

---

## 3. Reproducible builds

1. `SOURCE_DATE_EPOCH` is set and exported.
2. Build twice from clean trees with the same env.
3. Compare `output/stage-<profile>.sha256` and the image sha256.
4. `AEGIS_REPRO=1` emits the reproducibility digest for CI.
5. Release artifacts get an SBOM (`output/sbom-<profile>-<version>.json`) and
   a signature.

CI (`.github/workflows/v5.yml`) builds each profile in a FreeBSD VM and
stores the evidence.

---

## 4. Signing

```sh
# Key-based signing (openssl):
export AEGIS_SIGNING_KEY=/secure/aegis-release.key

# Sigstore/cosign preferred:
export COSIGN_KEY=/secure/cosign.key
```

The build signs the image and the SBOM. Verify:

```sh
cosign verify-blob --key cosign.pub --signature image.iso.sig image.iso
sha256 -c output/stage-desktop.sha256   # on the staged tree
```

Packages and updates use the same key. `pkg` is configured with
`signature_type: pubkey` in the `aegis_update` Ansible role.

---

## 5. CI gates

- `cargo test` for `piexed-fw`, `aegis-core`, `aegis-behavior`; build
  `aegis-crypt`.
- `sh scripts/aegis-v5-verify.sh`: docs, configs, profile completeness,
  JSON/XML validity, behavioral replay (6 alerts).
- Static analysis: clippy `-D warnings`, CodeQL, Semgrep.
- Supply chain: cargo-audit, cargo-vet, cargo-deny, Trivy, Syft SBOM.
- Fuzzing: AFL++ / cargo-fuzz, 1e9 execs, 0 crashes before sign-off.
- Reproducibility: two clean builds compare equal.
- Signature check: tampered artifact is refused.

---

## 6. Local checks (any host)

```sh
make test
make verify-v5
sh scripts/aegis-profile-setup.sh --check pi
sh scripts/aegis-profile-setup.sh --check desktop
sh scripts/aegis-profile-setup.sh --check server
sh scripts/aegis-profile-setup.sh --check enterprise
```

The Linux sandbox cannot build FreeBSD images or run pf/jails. It can run the
Rust tests and all config checks.

---

## 7. Cloud images

AWS EC2 uses the official FreeBSD 14.5 cloud-init ZFS AMI and a free-standing
AEGIS bundle. Build the bundle on FreeBSD:

```sh
make build-rust
sh scripts/cloud-bundle.sh server 9.1.0 output
```

The script refuses to run on Linux. A Linux build has Linux binaries and will
not execute on a FreeBSD AMI. Deploy with `deploy/cloud/aws/`; the module uses
SSM to find the AMI, has no inbound rule by default, requires IMDSv2 and
encrypts the root volume. See `docs/CLOUD.md`.

The bundle is not a Docker image. AEGIS-OS cannot run as a Docker container.

## 8. Installer and boot assets

The profile image build installs the real installer and the boot experience:

- `/usr/local/sbin/aegis-installer` — `bsdinstall` front end.
- `/usr/local/share/aegis-installer/payload.tgz` — configs, scripts, daemons,
  loader animation and splash. It contains no secrets.
- `/boot/lua/local.lua` — animated loader hook.
- `/boot/loader.conf.d/90-aegis.conf` — menu title, timeout and splash.
- `/boot/splash.bmp` — generated 640x400 8-bit splash.

The browser assistant is `installer/ui/index.html`. It prepares an answer file
and never formats a disk. The terminal installer does the disk work.

```sh
make installer-check
sh installer/aegis-installer.sh --check
sh installer/aegis-installer.sh --auto installer/answers/server.env --dry-run
```

See [INSTALLER.md](INSTALLER.md). A real install, loader animation and USB boot
must run on FreeBSD. They are NOT RUN in the Linux sandbox.

## 9. Toolchain for fuzzing (CI)

```sh
cargo install cargo-fuzz
cd src/aegis-core && cargo fuzz init && cargo fuzz run parser -- -max_total_time=600
# Full gate: 1e9 execs, 0 crashes. Runs in CI, not on a laptop.
```

---

## 10. Troubleshooting

| Symptom | Fix |
|---|---|
| `missing tool: poudriere` | `pkg install poudriere` on the FreeBSD host |
| cross-arch kernel skipped | use an ARM64 FreeBSD host or the CI arm64 runner |
| `pfctl: /etc/pf.conf: not found` | run profile setup first |
| missing TPM | expected in VMs; Attest locks secrets in enforce mode |
| reproducibility mismatch | check `SOURCE_DATE_EPOCH`, timezone, and file ordering |
| cosign key missing | falls back to openssl; set `COSIGN_KEY` for sigstore |
