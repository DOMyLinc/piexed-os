# Piexed AEGIS OS

The current project direction is a FreeBSD 14-STABLE-based operating system.
The FreeBSD implementation and AEGIS security components are being developed
on the [`freebuff/6909c053aae4909729d75d0c` branch](https://github.com/DOMyLinc/piexed-os/tree/freebuff/6909c053aae4909729d75d0c).
The default `main` branch still contains legacy Ubuntu 22.04 prototype code;
its scripts and documentation do not describe the current FreeBSD work.

The FreeBSD branch includes desktop, server, and ARM64 build profiles; pf, ZFS,
jails, and Capsicum configuration; and Rust-based AEGIS components for
firewall control, behavioral events, integrity, and incident logging. These
are development features, not an independent security certification. Its
latest end-to-end workflow has not completed successfully, and its sample
security evidence is explicitly illustrative. Do not treat generated artifacts
as production-ready.

> **Legacy `main` warning:** some Ubuntu build and installer scripts set a known
> default password, configure passwordless sudo, enable automatic login, and
> enable SSH. The review in [docs/SECURITY.md](docs/SECURITY.md) applies to that
> legacy code, not to the FreeBSD branch.

## Repository branches

- **FreeBSD development:** [current implementation and documentation](https://github.com/DOMyLinc/piexed-os/tree/freebuff/6909c053aae4909729d75d0c)
- **Legacy `main`:** Ubuntu prototype, retained while the FreeBSD work is developed.

## What is in legacy `main`

- Ubuntu-based desktop and server image build scripts
- Experimental installer and system utility scripts
- A small GTK package-store prototype
- Static project pages in [`preview/`](preview/)

Do not use the legacy `main` build scripts as the FreeBSD build. For FreeBSD
build, security, installer, and server documentation, use the development
branch linked above. No FreeBSD image has been independently certified.

## Documentation

- [Step-by-step project and build guide](docs/README.md)
- [Security review, limitations, and safe testing](docs/SECURITY.md)
- [Experimental server edition notes](docs/SERVER.md)
- [Installation status and safety](INSTALL.md)
- [Project specification (aspirational, not a feature guarantee)](SPEC.md)

## Build scripts

The legacy `main` build scripts use Ubuntu tooling (`debootstrap`,
`squashfs-tools`, `xorriso`, and GRUB utilities) and require a disposable
Ubuntu 22.04+ build environment with substantial disk space and root privileges. Review
[`scripts/master-build.sh`](scripts/master-build.sh) and the security notes
before execution. This is separate from the FreeBSD build on the development
branch.

The server build script in `main` is [`scripts/build-server.sh`](scripts/build-server.sh),
a legacy Ubuntu recipe with known default-account and service-exposure risks.
The FreeBSD server profile is in the development branch linked above; see its
server and cloud documentation before testing.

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
