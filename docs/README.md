# Legacy Ubuntu prototype guide

This guide documents the legacy Ubuntu prototype on the repository's `main`
branch; it is not the build guide for the current project direction. The
FreeBSD 14-STABLE implementation, installer, security stack, and build steps
are on the
[`freebuff/6909c053aae4909729d75d0c` development branch](https://github.com/DOMyLinc/piexed-os/tree/freebuff/6909c053aae4909729d75d0c).
Start with that branch's [build guide](https://github.com/DOMyLinc/piexed-os/blob/freebuff/6909c053aae4909729d75d0c/docs/BUILD.md),
[security matrix](https://github.com/DOMyLinc/piexed-os/blob/freebuff/6909c053aae4909729d75d0c/docs/SECURITY_MATRIX.md),
and [limits](https://github.com/DOMyLinc/piexed-os/blob/freebuff/6909c053aae4909729d75d0c/docs/LIMITS.md).
The FreeBSD work is still in development: its latest end-to-end workflow has
not completed successfully, and its sample evidence is illustrative rather
than a real device test.

## Contents

- [1. Understand the project status](#1-understand-the-project-status)
- [2. Prepare a safe build environment](#2-prepare-a-safe-build-environment)
- [3. Review the build scripts](#3-review-the-build-scripts)
- [4. Build and inspect an image](#4-build-and-inspect-an-image)
- [5. Test only in a disposable virtual machine](#5-test-only-in-a-disposable-virtual-machine)
- [6. Server edition](SERVER.md)
- [7. Security review and known blockers](SECURITY.md)
- [8. Get help and contribute](#8-get-help-and-contribute)

## 1. Understand the project status

The legacy `main` branch contains scripts for building Ubuntu chroots, desktop/server
packages, system tools, and an experimental installer. The GitHub Actions
workflow creates a filesystem image archive named `.iso`; it does not currently
set up the bootloader/live-ISO structure needed to establish that the artifact
is a bootable installer. No download should be described as a tested release
until it has been boot-tested and reviewed.

The legacy scripts also contain known insecure defaults, including the `piexed` /
`piexed` account, passwordless sudo, desktop autologin, and enabled SSH. Read
the [security review](SECURITY.md) before running them. Never use these images
on a production host or a computer with important data.

## 2. Prepare a safe build environment

Use a throwaway Ubuntu 22.04-or-newer amd64 virtual machine, not your personal
workstation. A full desktop build can consume tens of gigabytes of disk space;
the project specification's resource claims are unverified. Take a VM snapshot
before beginning.

1. Install Ubuntu in a disposable VM and update its package index:

   ```sh
   sudo apt update
   ```

2. Install the image-building tools:

   ```sh
   sudo apt install -y debootstrap squashfs-tools xorriso \
     grub-pc-bin grub-efi-amd64-bin mtools rsync git make
   ```

3. Clone the repository and inspect its state:

   ```sh
   git clone https://github.com/DOMyLinc/piexed-os.git
   cd piexed-os
   git status --short --branch
   ```

4. Read [`../scripts/master-build.sh`](../scripts/master-build.sh),
   [`../scripts/build-server.sh`](../scripts/build-server.sh), and
   [the security review](SECURITY.md). These scripts run privileged commands
   and install/configure system software. Do not proceed unless you understand
   the effects and are working in the disposable VM.

## 3. Review the build scripts

The legacy desktop master script assumes fixed `/workspace/piexed-os`
directories and uses `sudo`, `debootstrap`, and chroot package installation.
The Makefile's `build` target invokes it. Before building, check that the script
paths match your environment; a successful command alone does not mean the
result is bootable, safe, or suitable for installation.

The server script is separate. Follow [the server edition notes](SERVER.md);
do not expose its output to any network.

## 4. Build and inspect an image

From the disposable VM and repository root:

```sh
sudo make build
```

The script expects to write output beneath `/workspace/piexed-os/`. If that
directory is absent, do not create or change system directories blindly: review
the script and adjust the build environment deliberately. Inspect build logs
and output files. Treat any generated `.iso` as an **unverified build artifact**,
not an installer or release.

Before any release can be called installable, the project needs a reproducible
bootable-image pipeline, a safe first-user setup (no shared default password),
installer testing, checksums, and documented hardware/VM test results.

## 5. Test only in a disposable virtual machine

Do not flash an image to USB, select a physical disk, or run the included
installer on real hardware. If an image is confirmed bootable by a maintainer,
test it first in an isolated VM with:

1. A fresh snapshot and no shared folders or host credentials.
2. No bridged network; use host-only networking only if required.
3. A small disposable virtual disk with no data to preserve.
4. A record of boot, login, network, update, and shutdown results.
5. A rollback to the clean snapshot after testing.

The current repository does not yet document a safe, supported installation
procedure. See [`../INSTALL.md`](../INSTALL.md) for the current status.

## 8. Get help and contribute

Open a bug report or documentation issue at
[GitHub Issues](https://github.com/DOMyLinc/piexed-os/issues). Include the
commit, command, environment, and sanitized logs; never include passwords,
wallet seed phrases, private keys, or access tokens. Contributions should state
what was actually tested and must not claim security or hardware support without
reproducible evidence.

All editions and features are intended to remain free. Optional contributions
do not buy features, licenses, support, or privileged access. See
the [donation page](../preview/donation.html).
