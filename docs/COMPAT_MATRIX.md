# Piexed AEGIS Flavour Distro — Compatibility Matrix (honest)

Version 9.1.0 · Release v5 · FreeBSD 14-STABLE base.
Built and engineered by Piexed Inc Core Engineer.

This matrix lists what runs, how it runs, and what does not run. If a row says
"not tested", it was not tested. We do not claim a pass we did not see.

Legend:

- **Native** — FreeBSD package or port. First class.
- **Linuxulator** — Linux binary in a FreeBSD Linux ABI jail. Most CLI tools
  work; GUI apps and kernel modules do not.
- **VM** — runs inside bhyve, isolated.
- **No** — does not run.
- **Untested** — expected to work, but not run yet in this repository.

Test evidence: `scripts/linuxulator-test.sh` runs the Linux CLI tool list on a
FreeBSD host and writes `docs/LINUXULATOR_RESULTS.md`. In this Linux sandbox we
cannot run FreeBSD, so every Linuxulator row below stays **Untested** until
that script runs on a FreeBSD host or in CI.

Cloud and container deployment is documented in `docs/CLOUD.md`. The honest
summary: FreeBSD VMs work, AWS EC2 works with official FreeBSD AMIs, and native
Docker does not work.

---

## 1. Base ecosystems

| Ecosystem | Status | How | Workaround / note |
|---|---|---|---|
| FreeBSD `pkg` | Native | primary package manager | Use this first. |
| FreeBSD ports | Native | build from source | `poudriere` for images. |
| Rust / Cargo | Native | first class | `cargo build`, `cargo test` in repo. |
| Go | Native | first class | `go build`. |
| Python 3 | Native | first class | `pip` inside a venv, not system Python. |
| Node.js / npm | Native | first class | use `npm` in a jail for servers. |
| Ruby / PHP / Perl / Java | Native | pkg | version pinned per profile. |
| pkgsrc (NetBSD) | Native (optional) | extra coverage | `pkgin`; do not mix with pkg blindly. |
| Linux RPM / DEB | Linuxulator | `linux_base-rl9` (or `linux_base-c7`) | CLI tools mostly work; kernel modules and GUI do not. |
| AppImage | Linuxulator (best effort) | extract and run | Often blocked by FUSE/glibc. Test per app. |
| Nix | Experimental | native FreeBSD support is incomplete | Not supported for production. Use pkg. |
| Flatpak | **No** | needs Linux namespaces, cgroups, bwrap | Not supported. Use pkg or a Linux VM. |
| Snap | **No** | needs systemd + squashfs mounts | Not supported. |
| Docker / Podman | **No** | Linux kernel features (namespaces, cgroups v2, overlayfs) | Use bhyve VMs + FreeBSD jails. Migration guide in section 5. |
| systemd services | **No** | FreeBSD uses rc.d | rc.d equivalent or a jail. |
| Android apps | **No** (native) | no Android runtime on FreeBSD | Android in a bhyve VM only; manage devices via MDM. |
| iOS apps | **No** | iOS is closed, Apple-only | Manage iOS devices via MDM/APNs. |
| Windows apps | VM / Wine (best effort) | bhyve Windows VM or Wine | Wine is not a security boundary. Use a VM for untrusted apps. |

---

## 2. Linux CLI tools via Linuxulator (20+)

Status column is **Untested in this repo**. Run `scripts/linuxulator-test.sh`
on FreeBSD to fill `docs/LINUXULATOR_RESULTS.md`, then update this table.

| # | Tool | Expected | Why |
|---|---|---|---|
| 1 | `bash` | Pass | Linuxulator runs shell binaries well. |
| 2 | `coreutils` (`ls`, `cat`, `cp`) | Pass | basic syscalls supported. |
| 3 | `grep` / `sed` / `awk` | Pass | text tools, no special syscalls. |
| 4 | `curl` | Pass | network syscalls supported. |
| 5 | `wget` | Pass | same. |
| 6 | `git` | Pass | file + network syscalls. |
| 7 | `openssl` (Linux build) | Pass | no kernel modules. |
| 8 | `python3` (Linux build) | Pass | runs; some C extensions may fail. |
| 9 | `node` (Linux build) | Pass | commonly reported working. |
| 10 | `npm` | Pass | network + file. |
| 11 | `php` CLI | Pass | CLI only; FPM needs testing. |
| 12 | `ruby` | Pass | pure and common C extensions. |
| 13 | `java` (OpenJDK) | Pass | JVM runs; some `/proc` features differ. |
| 14 | `go` toolchain | Pass | builds Linux binaries. |
| 15 | `cargo` (Linux build) | Pass | builds; linking Linux libs may fail. |
| 16 | `gcc` | Pass | userspace compile only. |
| 17 | `make` | Pass | plain tool. |
| 18 | `cmake` | Pass | plain tool. |
| 19 | `rsync` | Pass | file syscalls. |
| 20 | `sqlite3` | Pass | file locking works. |
| 21 | `jq` | Pass | no syscalls of note. |
| 22 | `nmap` | Pass | raw sockets need jail privileges. |
| 23 | `tcpdump` | Pass / restricted | needs bpf device inside jail. |
| 24 | `htop` | Pass | reads `/proc`; some fields differ. |
| 25 | `ffmpeg` | Pass | CPU paths; hardware accel differs. |
| 26 | `apt` / `dpkg` | **Fail** | need Linux `/proc`, `/sys` and kernel state. |
| 27 | `yum` / `dnf` / `rpm` | **Fail** | same; RPM database and kernel assumptions. |
| 28 | `systemctl` | **Fail** | no systemd. |
| 29 | `snapd` | **Fail** | no Linux kernel. |
| 30 | GUI Linux apps (GTK/Qt) | **Fail** (mostly) | no X/Wayland bridge in Linuxulator; some run with a Linux X server, not supported. |

### Honest statement

"Runs most Linux CLI tools via Linuxulator. GUI Linux apps and kernel modules
do not work. Package managers that need systemd or Linux kernel state (apt,
dpkg, yum, dnf, rpm, snap) do not work. Details and evidence in this matrix and
`docs/LINUXULATOR.md`."

---

## 3. Mobile

| Item | Status | How |
|---|---|---|
| Android apps on AEGIS | **No** (native) | bhyve Linux VM + Android (Waydroid-style), 2 GB+ RAM, desktop/server only. |
| Android device management | Yes | Android Enterprise / DPC profile (`config/mdm/android-enterprise.json`), MDM. |
| iOS apps on AEGIS | **No** | impossible; iOS is closed. |
| iOS device management | Yes | MicroMDM / NanoMDM + APNs (`config/mdm/`), Wi-Fi/VPN profiles, FIDO2/WebAuthn login. |
| ADB over network | Yes (VM) | from the Android VM only. |
| Waydroid directly on FreeBSD | **No** | needs the Linux kernel. VM only. |

---

## 4. Virtualization, containers and cloud

| Option | Status | Note |
|---|---|---|
| FreeBSD jails | Native | primary isolation model. |
| bhyve VMs | Native | run Linux/Windows/Android guests. |
| Podman/Docker | **No** | use bhyve + jail. |
| Kubernetes node | **No** (native) | needs a Linux node. Run a Linux VM cluster. |
| `jail` + `rctl` | Native | CPU/memory caps per service. |
| `vm-bhyve` | Native | convenient bhyve management. |
| AWS EC2 | Native FreeBSD VM | official FreeBSD AMI; see `docs/CLOUD.md`. |
| AWS ECS/EKS/Fargate/Lambda | **No** | managed Linux container services. |
| Azure VM | Expected | FreeBSD Foundation image; not tested here. |
| Google Compute Engine | Expected | `freebsd-org-cloud-dev` images; not tested here. |
| OpenStack/Proxmox/KVM | Expected | FreeBSD qcow2/raw image; not tested here. |
| Cloudflare edge | Yes | Tunnel, Access, WAF, DNS; not tested here. |

### 4.1 Container reality

A Docker or Podman container needs a Linux kernel. AEGIS-OS has a FreeBSD
kernel, so it cannot be the container host and cannot be shipped as a Docker
image. A Linux bhyve guest can run Docker on the Server or Enterprise profile.
That guest is a separate Linux VM, not AEGIS-OS. See `docs/CLOUD.md` section 5.

---

## 5. docker2jail migration guide

Docker and Podman do not run on FreeBSD. A container is a process tree plus
isolation. A jail gives the same isolation with a FreeBSD-native tool.

1. **Inventory** the container: image, ports, volumes, env vars, command.
2. **Choose a base**: a FreeBSD jail with the app from pkg/ports. If the app
   is Linux-only, use a Linuxulator jail or a bhyve Linux VM.
3. **Create the jail** from `config/jails/jail.conf` (copy the `webapp`
   stanza), give it its own vnet and IP.
4. **Map volumes** to a ZFS dataset mounted at one path. Do not mount the
   host root.
5. **Map env vars** to `/etc/aegis/<service>.env`, mode 0600, owned by root.
6. **Map ports** through the jail vnet. Only the reverse proxy is reachable.
7. **Add rctl caps**: `rctl -a jail:<name>:memoryuse:deny=2G`.
8. **Start** with `service jail start <name>` and test with `jexec`.
9. **Secrets**: move from Docker secrets to Vault or SOPS.
10. **CI**: build with poudriere instead of `docker build`.

---

## 6. Test procedure (FreeBSD host)

```sh
pfctl -f /etc/pf.conf
sysrc linux_enable=YES linux64_enable=YES
service linux start
pkg install -y linux_base-rl9
sh scripts/linuxulator-test.sh | tee /tmp/linuxulator.out
```

The script writes `docs/LINUXULATOR_RESULTS.md` with a PASS/FAIL table. Only
then should a row in section 2 be changed from Untested to Pass or Fail.
