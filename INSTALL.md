# Piẻxed OS: build and install

The automated build produces an amd64 live desktop ISO based on Ubuntu 22.04 LTS. It boots in BIOS and UEFI mode and includes the XFCE desktop and Ubiquity installer. The live session does not use a baked-in default password.

## Download a release

Open [GitHub Releases](https://github.com/DOMyLinc/piexed-os/releases/latest) and download the `.iso` directly, or download the `.tar.gz` package. Verify the ISO with the `RELEASE-SHA256SUMS` file:

```bash
sha256sum -c RELEASE-SHA256SUMS
```

## Install on a PC or server

1. Back up files on the target machine. Installing an OS can erase its disk.
2. Write the ISO to a USB drive with Rufus on Windows, or with a USB imaging tool on Linux.
3. Boot the target from USB using its UEFI or BIOS boot menu.
4. Choose **Try or Install Piẻxed OS**. From the live XFCE desktop, open **Install Piẻxed OS**.
5. Follow the installer to select a disk, create a user, and complete installation; remove the USB before rebooting.

The release image is a desktop build intended for PCs and graphical server/VM hosts; it is not a headless server edition. For a virtual machine, attach the ISO as its virtual optical drive and boot it.

## Build locally on Ubuntu 22.04

The build requires an amd64 Ubuntu 22.04 host, an internet connection, root access, and several gigabytes of free disk space:

```bash
sudo apt update
sudo apt install -y debootstrap grub-efi-amd64-bin grub-pc-bin mtools squashfs-tools xorriso
git clone https://github.com/DOMyLinc/piexed-os.git
cd piexed-os
sudo make build VERSION=1.2.0
```

The ISO is written to `dist/`. To check its checksum after building:

```bash
cd dist
sha256sum piexed-os-1.2.0-amd64.iso
```

## Automatic builds and releases

Every push to `main` and every `v*` tag builds the ISO. Workflow runs also publish a 30-day downloadable artifact. Pushing a version tag such as `v1.2.0` additionally creates a GitHub Release containing the ISO, a `.tar.gz` package, and SHA-256 checksums. Builds can also be started from **Actions → Build and release Piẻxed OS → Run workflow**.
