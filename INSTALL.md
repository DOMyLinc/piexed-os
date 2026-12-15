# Piẻxed OS: build and install

Each release contains an amd64 Desktop ISO, an amd64 Server ISO, an Android Termux/UserLAnd installer bundle, and SHA-256 checksums. The two ISOs are based on Ubuntu 22.04 LTS, boot in BIOS and UEFI mode, and include the XFCE desktop installer. The live session does not use a baked-in default password.

## Download a release

Open [GitHub Releases](https://github.com/DOMyLinc/piexed-os/releases/latest) and choose the Desktop ISO, Server ISO, or Android bundle. Verify downloaded assets with `RELEASE-SHA256SUMS`:

```bash
sha256sum -c RELEASE-SHA256SUMS
```

## Install the Desktop or Server ISO

1. Back up files on the target machine. Installing an OS can erase its disk.
2. Write the ISO to a USB drive with Rufus on Windows, or with a USB imaging tool on Linux.
3. Boot the target from USB using its UEFI or BIOS boot menu.
4. Choose **Try or Install Piẻxed OS**. From the live XFCE desktop, open **Install Piẻxed OS**.
5. Follow the installer to select a disk, create a user, and complete installation; remove the USB before rebooting.

The Server ISO includes common server services alongside the graphical installer. For a virtual machine, attach the ISO as its virtual optical drive and boot it.

On the installed Server Edition, the firewall denies incoming traffic by default. From the local console, allow SSH before connecting remotely:

```bash
sudo ufw allow OpenSSH
sudo ufw status
```

## Install the Android bundle

On Android, install Termux and Termux:X11 from their official sources. Transfer and extract the Android `.tar.gz` bundle, then run `piexed-android-install.sh` from Termux. Use `piexed-android-x11.sh` to launch the desktop. The installer downloads its Ubuntu packages, so it needs an internet connection and sufficient free storage.

```bash
tar -xzf piexed-os-1.2.0-android.tar.gz
bash piexed-android-install.sh
```

## Build locally on Ubuntu 22.04

The build requires an amd64 Ubuntu 22.04 host, an internet connection, root access, and several gigabytes of free disk space:

```bash
sudo apt update
sudo apt install -y debootstrap grub-efi-amd64-bin grub-pc-bin mtools squashfs-tools xorriso
git clone https://github.com/DOMyLinc/piexed-os.git
cd piexed-os
sudo make build VERSION=1.2.0
```

All outputs are written to `dist/`. To build one ISO only, use `sudo make build-desktop VERSION=1.2.0` or `sudo make build-server VERSION=1.2.0`.

```bash
cd dist
sha256sum piexed-os-1.2.0-desktop-amd64.iso piexed-os-1.2.0-server-amd64.iso
```

## Automatic builds and releases

Every push to `main` and every `v*` tag builds the Desktop ISO, Server ISO, and Android bundle. Workflow runs publish a 30-day downloadable artifact. Pushing a version tag such as `v1.2.0` additionally creates a GitHub Release containing all three outputs and SHA-256 checksums. Builds can also be started from **Actions → Build and release Piẻxed OS → Run workflow**.
