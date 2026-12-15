# Security review and known limitations

**Scope:** This review covers selected legacy Ubuntu build, installer, and
security files on the repository's `main` branch. It does not cover the
FreeBSD 14-STABLE implementation on the
[`freebuff/6909c053aae4909729d75d0c` branch](https://github.com/DOMyLinc/piexed-os/tree/freebuff/6909c053aae4909729d75d0c).
The FreeBSD branch has its own security design and tests, but no independent
security certification. Its
[phase-evidence file](https://github.com/DOMyLinc/piexed-os/blob/freebuff/6909c053aae4909729d75d0c/docs/PHASE1_EVIDENCE.md)
labels sample output illustrative; its latest end-to-end CI workflow did not
complete successfully. This review is not a full audit or penetration test.

## Critical issues in legacy `main`

1. **Shared, known credentials and automatic login.** Multiple build scripts
   set `piexed` / `piexed` as the password, enable passwordless sudo, and enable
   desktop autologin. This grants anyone with local access an administrative
   session. Examples include `scripts/master-build.sh`,
   `scripts/build-server.sh`, `scripts/build-complete.sh`,
   `scripts/build-production.sh`, `scripts/build-android.sh`,
   `scripts/01-prepare.sh`, `scripts/build.sh`, both installer scripts, and
   `.github/workflows/build.yml`.
2. **Server services are enabled with shared credentials.** The server build
   enables SSH and multiple web/database services. Its firewall opens SSH,
   HTTP, and HTTPS. It also permits password authentication and listens on all
   interfaces. Do not expose this image or these defaults to a network.
3. **Installer can erase disks and uses hard-coded device paths.** The
   experimental installers use `wipefs`/`sgdisk` and later contain fixed
   `/dev/sda` references for boot and filesystem configuration. Disk selection,
   partitioning, encryption, and rollback paths are not sufficiently verified.
   Never run them on a physical disk or data-bearing VM.
4. **Build artifact is not established as bootable.** The current GitHub Actions
   workflow debootstraps a root filesystem and archives a workspace as an ISO,
   but does not demonstrate a complete, tested live-boot/installer layout.
   Its artifact must not be presented as a verified release.

## Other findings

- `scripts/security.sh` presents a broad security suite, but its settings have
  not been tested end-to-end. For example, its profile script writes
  `kernel.yama.ptrace_scope=0`, which weakens a Linux process-isolation control.
- The antivirus script in `scripts/security.sh` calls ClamAV with `--remove`
  over `/home`, `/tmp`, and `/var`; this can delete files without a recovery
  step. Review and change this behavior before running the script.
- `scripts/hardening.sh` changes PAM and system-wide permissions. Such changes
  can lock users out or break services; do not run it on a live machine.
- The repository includes security-related utilities (for example UFW,
  fail2ban, nmap, and hashcat) in some build recipes. Package names or scripts
  are not proof that a control is enabled, configured correctly, or effective.
- Claims such as “zero bugs,” “maximum security,” “300+ tools,” “no data
  collection,” and universal hardware compatibility are not substantiated by
  tests in this repository. Do not rely on them.

## Safe handling

- Build only inside a disposable VM with a snapshot.
- Do not use any current image on a production server or personal device.
- Do not expose the server build to a network.
- Do not run installer or hardening scripts on a system containing data you
  need.
- Change any default credentials immediately if you are investigating a
  disposable image; never reuse these credentials elsewhere.
- Verify downloads using independently published checksums once releases
  provide them. No checksum process is currently established.

## Release blockers

Before calling an image secure or ready for general use, the project should
remove shared credentials, implement a safe first-user setup, disable
unnecessary services by default, properly constrain SSH, repair and test the
installer against disposable disks, build a reproducible bootable ISO, and
publish checksums and test results. Security controls should be documented only
after they are verified on the produced image.

Report security issues privately to the repository maintainers rather than
posting exploit details publicly. Do not include secrets in reports.
