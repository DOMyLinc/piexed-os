# Piexed AEGIS OS 9.1.0 — Documentation

Version: 9.1.0 · Release: v5 · Flavour: Apple
Base: FreeBSD 14-STABLE
Built and engineered by Piexed Inc Core Engineer.

Piexed AEGIS OS is a lightweight, privacy-first FreeBSD distribution. It is not
a Linux distribution. It does not claim to run all Ubuntu packages, Android
apps, iOS apps, or Docker. It documents exactly what works and what does not.

---

## Start here

1. [Installer](INSTALLER.md) — Desktop, Server, Cloud, boot animation, USB.
2. [Multi-platform guide](MULTIPLATFORM.md) — Pi, Desktop, Server, Enterprise.
   Full setup steps for Raspberry Pi 4/5, desktop, cloud server, cluster.
3. [Architecture](ARCHITECTURE.md) — layers, kernel path, security model.
4. [Limits (honest)](LIMITS.md) — what AEGIS cannot protect against.
5. [Compatibility matrix](COMPAT_MATRIX.md) — Linux, Android, iOS, Docker,
   Flatpak, Snap, Nix, AppImage.
6. [Cloud and containers](CLOUD.md) — AWS EC2, other clouds, cloud-init, and
   the honest Docker limit.
7. [Security tool stack](INTEGRATION.md) — 15 tools, six deliverables each.

## Integration guides

- [Linuxulator](LINUXULATOR.md) — Linux CLI compatibility, enable and test.
- [MDM](MDM.md) — manage Android and iOS devices (does not run their apps).
- [Cloudflare](CLOUDFLARE.md) — Tunnel, Access, WAF, DNS, WARP, R2.
- [Team and multi-tenant](TEAM.md) — SSO, RBAC, tenants, Ansible, Terraform,
  GitOps.
- [Behavioral engine](BEHAVIORAL_ENGINE.md) — FreeBSD Falco equivalent via
  dtrace + OpenBSM + MACF.

## Cloud and containers

- **AWS EC2:** official FreeBSD 14.5 AMI, ZFS, cloud-init. See
  [CLOUD.md](CLOUD.md) and `deploy/cloud/aws/`.
- **Other clouds:** FreeBSD image or custom image, not a managed container
  service.
- **Docker/Podman:** not native. Linux containers run in a Linux bhyve guest.
  ECS, EKS, Fargate, Lambda and Cloud Run cannot host AEGIS-OS.

No cloud provider was used to test this repository. Runtime cloud status is
NOT RUN. Config checks only.

## Build and test

- [Build guide](BUILD.md) — `make aegis-pi|desktop|server|enterprise`,
  reproducible builds, SBOM, sigstore.
- [Cloud and containers](CLOUD.md) — AWS EC2, cloud-init, and Docker limits.
- [Test matrix](TEST_MATRIX.md) — per-profile tests with honest status.
- [Security tools inventory](SECURITY_TOOLS.md) — tools and skipped items.
- [Override model](OVERRIDE.md) — three-tier override.
- [Threat model](THREAT_MODEL.md), [red team](REDTEAM.md),
  [security matrix](SECURITY_MATRIX.md), [roadmap](ROADMAP.md),
  [features](FEATURES.md), [user guide](USER_GUIDE.md).

---

## Profiles

| Profile | Target | Idle RAM | Boot | Build |
|---|---|---|---|---|
| AEGIS-Pi | Raspberry Pi 4/5 (ARM64) | < 300 MB | < 5 s | `make aegis-pi` |
| AEGIS-Desktop | x86_64 / ARM64 | < 400 MB | < 4 s | `make aegis-desktop` |
| AEGIS-Server | x86_64 / ARM64 | < 1 GB | < 8 s | `make aegis-server` |
| AEGIS-Enterprise | multi-node x86_64 | < 2 GB/node | < 10 s | `make aegis-enterprise` |

One security core. Profiles differ only in tool bundle and resource budget.

---

## Install (short)

```sh
# Build on FreeBSD 14:
make aegis-desktop

# Boot a FreeBSD 14 live environment with this repository, then:
sudo sh installer/aegis-installer.sh

# Or use an answer file:
sudo sh installer/aegis-installer.sh --auto installer/answers/desktop.env
```

The installer runs `bsdinstall`, creates a ZFS root, applies the edition and
installs the animated Piexed AEGIS OS loader. The browser assistant
`installer/ui/index.html` only prepares an answer file. See
[INSTALLER.md](INSTALLER.md).

Pi: see [MULTIPLATFORM.md](MULTIPLATFORM.md) section 3.
Server: see [MULTIPLATFORM.md](MULTIPLATFORM.md) section 5.
Enterprise: see [MULTIPLATFORM.md](MULTIPLATFORM.md) section 6 and
[TEAM.md](TEAM.md).

---

## Honest claims

AEGIS-OS claims:

- Default-deny inbound network (pf).
- Every service in a jail, with Capsicum and rctl caps.
- Signed boot and signed updates where hardware supports it.
- Hash-chained audit for privileged actions.
- No telemetry, no tracking.
- Rust-first security code with `#![forbid(unsafe_code)]`.
- Documented limits for every control.

AEGIS-OS does **not** claim:

- "Unhackable", "zero bugs", "runs everything".
- Native Android or iOS apps.
- Docker/Podman support.
- Native deb/rpm packages.
- Protection against a compromised CPU or firmware below the OS.

See [LIMITS.md](LIMITS.md) for the full list and safe break-on-purpose paths.

---

## Getting help

- Issues: https://github.com/DOMyLinc/piexed-os/issues
- Security reports: see `SECURITY.md` policy in the repository
- Documentation index: this file

---

## License

AEGIS-OS is released under GPL-3.0 (see `LICENSE`). Individual components
keep their own licenses.
