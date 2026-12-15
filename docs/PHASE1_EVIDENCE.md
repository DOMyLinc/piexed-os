# AEGIS-OS Titanium — Phase 1 Evidence (Sample)

This file shows the expected output of scripts/phase1-verify.sh on a hardened
FreeBSD 14-STABLE host. It is a template. Run the script on real hardware to
produce actual evidence. A real run must be attached to the release.

## Sample boot log (abridged)

```
FreeBSD 14.0-STABLE AEGIS-OS-Titanium
Copyright (c) 1992-2024 The FreeBSD Project.
CPU: ... (4 cores)
real memory  = 4294967296 (4096 MB)
avail memory = 3982341120 (3798 MB)
...
AEGIS: MAC framework initialized (mac_portacl, mac_partition, mac_bsdextended)
AEGIS: Capsicum capability mode available
AEGIS: pf anchor loaded, default-deny active
AEGIS: GELI provider gpt/aegis-root attached
AEGIS: TPM 2.0 measured boot OK (PCR 0-7,9)
AEGIS: aegis-core daemon started (pid 412)
AEGIS: aegis-fw daemon started (pid 413)
AEGIS: aegis-update timer armed
Boot complete in 3.4s
```

## Sample sysctl proof

```
PASS  kern.elf64.aslr.enable = 1
PASS  security.bsd.see_other_uids = 0
PASS  security.bsd.see_other_gids = 0
PASS  security.bsd.unprivileged_read_msgbuf = 0
PASS  security.bsd.hardlink_check_uid = 1
PASS  security.bsd.hardlink_check_gid = 1
PASS  kern.randompid = 1
PASS  MAC modules loaded
PASS  Capsicum capability mode available
PASS  pf running
PASS  default-deny rule present
INFO  no GELI providers (expected on non-encrypted dev host)
INFO  no TPM device (expected in VM)
PASS  aegis-fw installed
PASS  aegis-core installed
PASS  aegis-crypt installed
PASS  aegis-update installed
PASS  UEFI loader present
PASS  aegis-core check
=== Result: PASS ===
```

## How to reproduce

1. Boot a FreeBSD 14-STABLE VM or hardware with AEGIS-OS installed.
2. Run: `sh scripts/phase1-verify.sh > phase1-evidence.txt 2>&1`
3. Attach phase1-evidence.txt to the release.

Note: the sample above is illustrative. Real evidence must come from a real run.
No claim of verification is made until a real run is attached.
}