# Installation status

**There is no supported, verified Piexed OS installer image at this time.**
Repository scripts currently target Ubuntu 22.04 Linux, not FreeBSD. The
GitHub Actions workflow does not yet demonstrate a bootable live installer.

Do not flash generated artifacts to USB, select a real disk in the experimental
installer, or use these scripts on a machine that contains data you need. The
installer uses destructive disk commands, includes hard-coded `/dev/sda`
references, and has not been validated with its advertised partitioning and
encryption options. Build recipes also contain known default credentials.

## Safe project exploration

1. Use a disposable Ubuntu 22.04-or-newer amd64 virtual machine.
2. Take a snapshot before cloning or building.
3. Follow the [project build guide](docs/README.md) and review
   [security limitations](docs/SECURITY.md).
4. Do not connect the VM to a public or bridged network.
5. Only test an image in a disposable VM after a maintainer verifies that it
   boots; use a throwaway virtual disk with no data to preserve.

An installation guide will be added after a bootable image and safe installer
have been built and tested. Until then, do not treat any `.iso` artifact as
installable or production-ready.
