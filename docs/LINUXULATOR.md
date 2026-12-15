# Linuxulator Guide (Linux binary compatibility)

Piexed AEGIS Flavour Distro 9.1.0 · v5 · FreeBSD 14-STABLE.
Built and engineered by Piexed Inc Core Engineer.

FreeBSD is not Linux. It cannot run Linux binaries natively. The Linuxulator
is FreeBSD's Linux ABI emulation. It runs many Linux CLI tools and servers.
It does not run Linux kernel modules, and most GUI Linux apps do not work.

This guide shows how to enable it, how to test it, and what the limits are.

---

## 1. Enable the Linuxulator

```sh
sysrc linux_enable=YES
sysrc linux64_enable=YES
service linux start
kldstat | grep linux
```

`linux64_enable` is for 64-bit Linux binaries. Keep both on for a mixed
userland.

---

## 2. Install a Linux userland

Install one base at a time. `linux_base-rl9` (Rocky Linux 9 / RHEL 9) is the
modern choice and is closest to CentOS/RHEL 9. `linux_base-c7` is for older
binaries.

```sh
pkg install -y linux_base-rl9
# Optional, for old binaries:
# pkg install -y linux_base-c7
```

Do not install both into the same root without care: `linux_base-*` packages
conflict by design. Use separate jails if you need both.

### Test that the ABI works

```sh
kldload linux64
/usr/compat/linux/bin/echo "linux ABI works"
/usr/compat/linux/bin/uname -a
```

---

## 3. Run a Linux binary

```sh
/usr/compat/linux/bin/bash
/compat/linux/bin/bash -c 'echo hello from Linuxulator'
```

For a Linux app with its own dynamic libraries, put it under
`/compat/linux/opt/<app>` and run it with the Linux `ld.so` if needed:

```sh
/compat/linux/lib64/ld-linux-x86-64.so.2 /compat/linux/opt/app/app
```

---

## 4. Jails (recommended for services)

Run Linux services in a jail so they cannot see host files. A Linux jail uses
the Linux userland inside the jail root and a `linux` fstab entry.

```sh
# Example: a Linux CLI service jail (see config/jails/jail.conf)
mkdir -p /usr/local/jails/linuxapp
mount -t devfs devfs /usr/local/jails/linuxapp/dev
# copy or pkg-install the Linux base into the jail root
jail -c name=linuxapp path=/usr/local/jails/linuxapp \
  host.hostname=linuxapp.aegis.local ip4.addr=lo1\|10.77.3.10 \
  exec.start="/bin/sh /etc/rc" persist
```

Add rctl caps and a pf rule for the jail IP. Do not give the jail raw sockets
unless the tool needs them.

---

## 5. Test procedure (evidence)

```sh
sh scripts/linuxulator-test.sh
```

The script runs this list and records PASS/FAIL in
`docs/LINUXULATOR_RESULTS.md`:

1. `bash -c 'echo ok'`
2. `ls`, `cat`, `cp`, `mv`, `rm`
3. `grep`, `sed`, `awk`
4. `curl`, `wget`
5. `git --version`
6. `openssl version`
7. `python3 -c 'print(1+1)'`
8. `node -e 'console.log(1+1)'`
9. `npm --version`
10. `php -v`
11. `ruby -e 'puts 1+1'`
12. `java -version`
13. `go version`
14. `cargo --version`
15. `gcc --version`
16. `make --version`
17. `cmake --version`
18. `rsync --version`
19. `sqlite3 :memory: 'select 1;'`
20. `jq --version`
21. `nmap --version`
22. `tcpdump --version`
23. `htop --version`
24. `ffmpeg -version`
25. **expected fail**: `apt --version`
26. **expected fail**: `dpkg --version`
27. **expected fail**: `yum --version`
28. **expected fail**: `dnf --version`
29. **expected fail**: `rpm --version`
30. **expected fail**: `systemctl --version`

If a tool is missing, the script records `SKIP`, not `PASS`. A missing tool
is not a pass.

---

## 6. Honest limits

- **apt/dpkg/yum/dnf/rpm do not work.** They need Linux kernel interfaces
  and a Linux `/proc`/`/sys` state that the Linuxulator does not provide.
- **systemd does not work.** FreeBSD uses rc.d. Linux services that hard-require
  systemd must run in a Linux VM (bhyve).
- **GUI Linux apps mostly do not work.** There is no Linux X/Wayland server
  integration. Some apps run headless.
- **Linux kernel modules do not work.** No Linux `.ko` modules.
- **glibc version matters.** A binary built against a newer glibc than the
  installed `linux_base` may fail.
- **ioctls and `/proc` differ.** Hardware tools, container runtimes, and
  sandboxing tools often fail.
- **No Docker/Podman.** See `docs/COMPAT_MATRIX.md` for the jail migration guide.
- **Security:** a Linuxulator process is still a FreeBSD process, but it is
  untrusted Linux code. Run it in a jail, with pf rules and rctl caps.

---

## 7. Update and removal

```sh
pkg upgrade linux_base-rl9
# or, for a clean reset:
pkg delete linux_base-rl9
rm -rf /compat/linux
```

Re-run `scripts/linuxulator-test.sh` after an upgrade to refresh evidence.
