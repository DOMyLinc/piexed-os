# Piẻxed OS

Piẻxed OS is an early-stage Linux distribution project. The current build scripts
target Ubuntu 22.04 (Jammy) on amd64; **this repository is not FreeBSD-based**.
The source is public, but its generated images and installer have not yet been
verified as safe or bootable. Do not install them on a production machine or
device containing data you need.

> **Security status:** prototype, not production-ready. Some existing build and
> installer scripts set a known default password, configure passwordless sudo,
> enable automatic login, and enable SSH. See [the security review](docs/SECURITY.md)
> before running any script.

## What is in this repository

- Ubuntu-based desktop and server image build scripts
- Experimental installer and system utility scripts
- A small GTK package-store prototype
- Static project pages in [`preview/`](preview/)

These are project contents, not a guarantee that every listed feature works or
is present in an ISO. The repository does not currently provide a verified,
official install image. Check [releases](https://github.com/DOMyLinc/piexed-os/releases)
for an explicitly published release; do not treat Actions artifacts as stable
release downloads.

## Documentation

- [Step-by-step project and build guide](docs/README.md)
- [Security review, limitations, and safe testing](docs/SECURITY.md)
- [Experimental server edition notes](docs/SERVER.md)
- [Installation status and safety](INSTALL.md)
- [Project specification (aspirational, not a feature guarantee)](SPEC.md)

## Build scripts

The current build scripts use Ubuntu tooling (`debootstrap`, `squashfs-tools`,
`xorriso`, and GRUB utilities) and require a disposable Ubuntu 22.04+ build
environment with substantial disk space and root privileges. Review
[`scripts/master-build.sh`](scripts/master-build.sh) and the security notes
before execution. The current GitHub Actions workflow does not yet create a
verified bootable installer ISO.

The server build script is [`scripts/build-server.sh`](scripts/build-server.sh).
It is experimental and inherits the default-account and service-exposure risks
described in the [server notes](docs/SERVER.md). Do not expose it to a network.

## Security and reporting issues

Do not run installer or hardening scripts on a system you rely on without
reviewing their effects first. Report reproducible problems through
[GitHub Issues](https://github.com/DOMyLinc/piexed-os/issues). Do not send
passwords, private keys, or other secrets in an issue.

## Support the project

All current and future editions are intended to remain free, with all features
available to everyone. Donations are optional and do not purchase a license,
unlock features, or promise support. The suggested one-time supporter amount is
$10 USD, but you may choose any amount or nothing at all. See
[donation options](preview/donation.html).

## License

See [LICENSE](LICENSE). Third-party software included or referenced by the
project remains subject to its own license.
