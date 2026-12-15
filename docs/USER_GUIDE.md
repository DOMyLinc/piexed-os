# AEGIS-OS User Guide

## Install

Boot a FreeBSD 14 live environment with the repository, then run:

```sh
sudo sh installer/aegis-installer.sh
```

Choose Desktop, Server or Cloud, the disk, the user and the network. If you
enable encryption, type the GELI passphrase at every boot. The installer asks
for your password in the terminal and stores only its SHA-512 hash.

An answer file is supported: `--auto installer/answers/desktop.env`. The browser
page `installer/ui/index.html` prepares an answer file and does not format a
disk. See [INSTALLER.md](INSTALLER.md).

## First boot

Unlock the disk if encryption is on. The animated Piexed AEGIS OS loader runs,
then the desktop loads AEGIS Shield automatically.

## Cloud first boot

On AWS EC2, use the AEGIS Server or Enterprise AMI. The instance uses the
official FreeBSD cloud-init image and then applies the signed AEGIS bundle.

Check that first boot completed:

```sh
cat /etc/aegis/cloud.conf
pfctl -s info
jls
aegis-core check
```

If `/etc/aegis/cloud.conf` is missing, the bundle check failed. Read
`/var/log/cloud-init-output.log`. Do not open ports to "fix" it. See
[CLOUD.md](CLOUD.md).

Docker is not available on the host. Use a Linux bhyve guest for Linux
containers, or use a separate Linux service.

## AEGIS Shield

Open "AEGIS Shield" from the dock or Launchpad. Modules:

- Dashboard: threat score, CPU/RAM/net, boot integrity
- Threats: quarantine list, allow/deny, YARA hits
- Firewall: pf rules, per-app egress, geo-block, DoH/DoT
- Encryption: per-volume status, key manager, shred/wipe
- App Permissions: capability consent per app
- Network Monitor: live connections, process attribution, beacons
- Integrity: hashes, veriexec violations, rollback
- Incident Log: hash-chained audit log, export
- Override Manager: 3-tier limit model (HARDENED / CONTROLLED / BREAK-GLASS), revoke, audit
- Updates: signed OTA, CVE delta

## Terminal

Open Terminal. Type `help` for commands. SSH: `ssh user@host`.

## Donate / Contribute

Menu bar heart icon or the Donate app. Fiat/card and crypto accepted.

## Privacy

No telemetry. No tracking. See PRIVACY.md.
