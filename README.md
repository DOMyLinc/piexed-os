# Piexed AEGIS OS 9.1.0

**Piexed AEGIS OS — FreeBSD 14-STABLE base — Privacy first — Security by design**

A lightweight, polished, fully functional FreeBSD-based operating system with a
custom inner security layer (AEGIS Core) and a military-grade security control
panel (AEGIS Shield).

## Highlights

- FreeBSD 14-STABLE base, scales from 256 MB to TB RAM
- AEGIS Core: behavioral EDR, fileless catcher, rootkit/ransomware detection
- AEGIS Shield: security control panel (Dashboard, Threats, Firewall, Encryption,
  App Permissions, Network Monitor, Integrity, Incident Log, Override Manager, Updates)
- Military-grade, post-quantum-ready crypto (AES-256, ChaCha20, X25519, Ed25519,
  Argon2id, HKDF, BLAKE3)
- Zero telemetry, zero tracking, open source
- Professional installer for Desktop, Server and Cloud, with ZFS, GELI and key-only SSH
- Animated Piexed AEGIS OS loader on boot and restart
- CI builds profile images, cloud bundles and installer packs on every push
- Reproducible builds, SBOM, sigstore signatures
- Cloud path: AWS EC2 FreeBSD AMI, cloud-init, Terraform; no native Docker

## Documentation

- [Architecture](docs/ARCHITECTURE.md)
- [Roadmap](docs/ROADMAP.md)
- [Threat model](docs/THREAT_MODEL.md)
- [Security matrix](docs/SECURITY_MATRIX.md) (940 cases)
- [Installer](docs/INSTALLER.md) (Desktop, Server, Cloud; boot animation)
- [Cloud and containers](docs/CLOUD.md) (AWS EC2; Docker limit)
- [Red-team report](docs/REDTEAM.md)
- [Build guide](docs/BUILD.md)
- [User guide](docs/USER_GUIDE.md)
- [Limits (honest)](docs/LIMITS.md)
- [Override guide (3-tier)](docs/OVERRIDE.md)
- [Security tools stack](docs/SECURITY_TOOLS.md)
- [Compatibility matrix](docs/COMPAT_MATRIX.md)
- [Phase 1 evidence](docs/PHASE1_EVIDENCE.md)

## Components

- `src/piexed-fw`: enterprise firewall daemon (Rust, std only)
- `src/aegis-core`: inner security layer (Rust, std only) — behavioral EDR + 5 backdoor-hardening subsystems (override engine, assume-breach, audited root, attest, code integrity)
- `src/aegis-crypt`: crypto helper (Rust, wraps OpenSSL)
- `preview/os/index.html`: interactive OS preview (AEGIS Shield included)

## Install

The real installer runs on FreeBSD:

```sh
sudo sh installer/aegis-installer.sh
```

It writes a `bsdinstall` answer file and installs to the selected disk. The
browser assistant at `installer/ui/index.html` prepares an answer file only and
never formats a disk. See [docs/INSTALLER.md](docs/INSTALLER.md).

## Preview

Serve `preview/os/` on port 3000. The boot animation demo is
`branding/boot/welcome.html`.

## Download page

The `dlthings/` folder is published as the GitHub Pages site. It provides
direct download links to the GitHub Releases and the full documentation.

## Donate / Contribute

- Fiat/card: https://piexed.eu.org/donate
- Crypto: BTC (Segwit) bc1qv8mexjwujge9rccrwaydzq79jkg50ery0gfwku · USDT (TRX) TBN6Ts5eHExWCbQRShADvVtzQTauuJB77X · USDC (Base) 0x2A7E50B2cc11ddd3B4280E05DcEBaD67E32d9256
- Piexed AEGIS OS is free. All editions, including Server premium, are unlocked. A $10 lifetime donation is optional.
- Contribute: https://github.com/DOMyLinc/piexed-os
