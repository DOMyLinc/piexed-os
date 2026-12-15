# Piexed AEGIS OS Installer

Version 9.1.0. Base: FreeBSD 14-STABLE.

The installer is a real `bsdinstall` front end. It asks a few questions, writes
a `bsdinstall script` answer file, and runs `bsdinstall` on the selected disk.
It is not a web page that formats a disk.

Status: the script, answer files, loader animation and UI are checked statically.
A full install, a USB boot and the loader animation are **NOT RUN** without a
FreeBSD host or a FreeBSD CI run.

---

## 1. Editions

| Edition | What it installs | SSH |
|---|---|---|
| Desktop | FreeBSD base, Shield, desktop packages, FIDO2/TPM configs | Optional |
| Server | Headless base, Wazuh, Suricata, CrowdSec, jails | Required, key only |
| Cloud | Server profile + cloud-init attempt + key-only SSH | Required, key only |

Every edition uses the same AEGIS security core. The edition changes the tool
bundle and the cloud-init step only.

Android apps are not native. The OS ships an MDM configuration pack for Android
devices. Cloudflare is a deployment configuration, not an OS image.

---

## 2. Interactive install

Boot a FreeBSD 14 live environment that contains this repository, then:

```sh
sudo sh installer/aegis-installer.sh
```

The questions are:

1. Edition: Desktop, Server or Cloud.
2. Disk: `ada0`, `nvd0`, `da0`, `vtbd0` and so on. The live disk is refused.
3. Hostname and administrator user. Root is not a login account.
4. Password. The installer stores only a SHA-512 crypt hash in the answer file.
5. Network: DHCP or static IPv4.
6. SSH public key. Server and Cloud require one.
7. GELI encryption for the ZFS root.

The installer writes a temporary mode-0600 answer file. `bsdinstall` erases the
disk, installs the base, and runs the AEGIS post-install script in the new root.

The post-install script:

- creates the wheel user and sets the password hash;
- writes network, hostname and timezone settings;
- installs one `authorized_keys` file and sets `PasswordAuthentication no`;
- installs `sudo` and locks root only after `sudo` works;
- applies the selected profile with `scripts/aegis-profile-setup.sh`;
- installs cloud-init on the Cloud edition when a package is available;
- installs `/boot/lua/local.lua`, `/boot/loader.conf.d/90-aegis.conf` and
  `/boot/splash.bmp`;
- writes `/etc/aegis/install.conf`.

---

## 3. Answer file

```sh
sudo sh installer/aegis-installer.sh --auto installer/answers/server.env
```

```sh
AEGIS_PROFILE=server
AEGIS_DISK=ada0
AEGIS_HOSTNAME=aegis
AEGIS_USERNAME=aegis
AEGIS_ASK_PASSWORD=yes
AEGIS_SSH_PUBLIC_KEY='ssh-ed25519 AAAA... you@example'
AEGIS_ENCRYPT=yes
AEGIS_NET_MODE=dhcp
AEGIS_IFACE=em0
AEGIS_TZ=UTC
AEGIS_NO_REBOOT=yes
```

`AEGIS_ASK_PASSWORD=yes` asks in the terminal and keeps the password out of the
file. If you need a fully unattended install, set `AEGIS_PASSWORD_HASH` to a
hash from `openssl passwd -6`. Do not put a plaintext password in a file.

Validate without touching a disk:

```sh
sh installer/aegis-installer.sh --auto installer/answers/server.env --dry-run
```

Check tools and assets:

```sh
sh installer/aegis-installer.sh --check
```

---

## 4. Boot and restart animation

The real FreeBSD loader loads `/boot/lua/local.lua` through
`try_include("local")`. The animation draws the Piexed AEGIS OS mark, a spinner
and a progress bar, then boots the selected kernel. The loader falls back to
the stock menu if the Lua hook is missing or the console is serial.

Files:

- `branding/boot/local.lua` — animated loader hook.
- `branding/boot/loader.conf.aegis` — installed as
  `/boot/loader.conf.d/90-aegis.conf`.
- `branding/boot/splash.bmp` — generated 640x400 8-bit splash.
- `branding/boot/welcome.html` — visual reference and web demo. This is not the
  boot loader.

Generate the splash on any host:

```sh
python3 scripts/gen-splash-bmp.py build/splash.bmp
```

The loader animation is not a graphical compositor. It runs in the loader
console and uses loader Lua APIs. The HTML file shows the motion design; it does
not prove that the loader animation runs on hardware.

---

## 5. USB and server media

Build a profile image on FreeBSD:

```sh
make aegis-desktop
make aegis-server
```

Write the image to a USB device (replace `sdX` with the real device):

```sh
sudo dd if=output/aegis-os-desktop-9.1.0.iso of=/dev/sdX bs=4m status=progress
```

The CI jobs build the profile images, the installer bundle, the cloud bundle,
the Android MDM pack and the Cloudflare pack. Every artifact is attached to a
GitHub Release for a `v*` tag.

The repository does not yet ship a separate live "installer-only" ISO. The
installer runs from a FreeBSD 14 live environment or from the release media.
Do not describe a profile image as an installer image.

---

## 6. Honest limits

- `bsdinstall`, ZFS, GELI, pf, jails and the loader were not run in the Linux
  sandbox. Runtime status is NOT RUN.
- The cloud-init package name varies by FreeBSD release. The installer tries
  `py312-cloud-init`, `py311-cloud-init`, then `cloud-init`, and continues if
  none is available.
- A Cloud install is not an AWS AMI. The Terraform path uses the official
  FreeBSD cloud-init AMI and the AEGIS bundle.
- Android is MDM-only. AEGIS is not an Android OS.
- Cloudflare is configuration. It is not an OS image.
- An encrypted root asks for the GELI passphrase at every boot. The loader
  animation does not bypass that prompt.
