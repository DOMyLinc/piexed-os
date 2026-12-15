# AEGIS-OS Titanium — Architecture

Version: Titanium v3 · Base: FreeBSD 14-STABLE · Codename: Titanium

This document describes the system design, the kernel config, the module layout,
how the four detection layers connect, and how the three-tier override model
integrates. It is the source of truth for the build.

---

## 0. Reality check (read first)

AEGIS-OS is honest about what it can and cannot do. The limits are stated up
front. See docs/LIMITS.md for the full list and how to break each limit on
purpose. See docs/OVERRIDE.md for the override model.

| Claim | Limit | Decision |
|---|---|---|
| FreeBSD on phone, desktop, server, Android | FreeBSD runs on phone-class ARM, desktop, and server. Android needs the Linux kernel (Binder, ashmem, ART). There is no native Android on FreeBSD. | Android is an optional Linux-compat profile, never a baseline. Base targets 256 MB RAM. Android target is 2 GB on a Linux compat jail. |
| Run all Linux packages (deb/rpm) natively | FreeBSD uses pkg/ports. Linux binaries run through the Linuxulator, which does not cover every modern syscall. | Native packages are pkg + ports. Linux binaries run in a Linuxulator jail. No claim of "native deb/rpm". |
| Super computer OS, MB to TB RAM | FreeBSD scales to TB RAM and many cores. Good fit. | Keep FreeBSD. Tune ZFS ARC, scheduler, and NUMA for the Server tier. |
| All languages out of the box | Rust, Python, Ruby, PHP, Go, Node, C/C++, Perl, Java ship in pkg/ports. | A default metapackage installs them. Heavy toolchains stay optional. |
| "Zero bugs" | A slogan cannot be tested. | Replace with measurable properties (section 11): verified boot, default-deny network, MAC on every service, encrypted disk, signed updates. |
| One OS for phone, desktop, server | Different firmware, power, and update rules. | One source tree, three build profiles, one package format. |

An OS that claims zero bugs is not credible. An OS with a published threat
model, a reproducible build, and a CVE process is.

---

## 1. Design principles

1. One source tree, many profiles: mobile, desktop, server. Same packages, same
   kernel source, different config sets.
2. Compatibility is a contract. A package that runs on FreeBSD 14 runs here.
   The test suite proves it on every release.
3. Small by default. No service runs unless a profile enables it. Idle RAM
   budget is a build gate, not a hope.
4. Deny by default. Network, IPC, devices, and syscalls start closed.
5. Every claim has a test. Performance, security, and compatibility claims live
   in CI. A claim without a test is marketing.
6. Boring where it matters. Use upstream FreeBSD STABLE, ZFS, pf, and OpenSSL.
   Innovate in the shell, the security policy, and the update system.
7. Honest limits are a feature. Every limit is documented in LIMITS.md with
   why, how to break it on purpose, and what happens if you do.
8. Every security control has a documented, audited, reversible override
   (three-tier model). A control without an override is security theater.
9. Legit users must get work done. Every security feature passes a
   "can a real user still work?" test (dev, gaming, office, video, browsing).

---

## 2. Layered architecture

```
+------------------------------------------------------------------+
| L6  Experiences     AEGIS Shell (Wayland/X11) . mobile shell . tui |
+------------------------------------------------------------------+
| L5  Applications    pkg/ports . Flatpak (Linux compat) . Android (compat) |
+------------------------------------------------------------------+
| L4  Services        aegis-fw (pf) . aegis-id . aegis-update        |
|                     aegis-audit . aegis-netmon . aegis-core daemon |
+------------------------------------------------------------------+
| L3  System runtime  libc . rc.d . D-Bus . PipeWire . Linux compat  |
+------------------------------------------------------------------+
| L2  Kernel          FreeBSD 14-STABLE + AEGIS patch set (MAC, sched, zfs) |
+------------------------------------------------------------------+
| L1  Platform        UEFI . ACPI . device tree . TPM 2.0 . firmware  |
+------------------------------------------------------------------+
```

### 2.1 Kernel strategy

FreeBSD is the base. The patch set stays small and upstreamable.

| Stage | Kernel | What changes | User-visible result |
|---|---|---|---|
| K0 (now) | FreeBSD 14-STABLE generic | Branding, config, userspace hardening | A respin. Works today. |
| K1 | FreeBSD + AEGIS patch set | MAC framework tuning, zfs tuning, sched tuning, signed modules | Lower RAM, faster boot, enforced MAC |
| K2 | Self-built FreeBSD | Own kernel config per profile, own module signing key, firmware split | Full control of the kernel package |
| K3 | FreeBSD + Rust components | Rust network filter hooks, Rust crypto helpers where accepted | Memory-safe hot paths |
| K4 | FreeBSD + userspace services split | FUSE/ext4-in-userspace experiments, netstack prototype | Measured reliability gain |
| K5 | Microkernel core + FreeBSD ABI server | Only if K4 proves the ABI server | Conditional, year 3+ |

Do not skip K1-K2. K5 without K2 means you cannot build, sign, or patch your
own kernel.

The kernel is not where most bugs hurt users. The shell, the installer, and the
update path are. Fund those first.

### 2.2 Compatibility layer

Native packages (pkg + ports):

- aegis-pkg wraps pkg and ports. One transaction engine, one dependency solver.
- pkg and portmaster remain as compatibility front ends.
- File layout: FHS with /usr merged where FreeBSD allows.
- Test gate: the top 1,000 FreeBSD ports install and start in a VM on every merge.

Linux binaries (deb/rpm and others):

- Run through the Linuxulator (FreeBSD's Linux ABI emulation) in a jail.
- Not every modern Linux binary works. glibc version, kernel version, and
  ioctls must match.
- No claim of "native deb/rpm". The honest claim is "Linux binaries run in a
  compatibility jail, with documented limits."

Android apps:

- Android needs the Linux kernel (Binder, ashmem, ART). FreeBSD has no native
  Android runtime.
- Option A: a Linuxulator jail running a minimal Linux userspace plus Waydroid.
  Heavy, about 2 GB RAM, slow on Pi.
- Option B: dual-boot or a separate Linux partition for Android.
- Decision: Android is an optional, documented, best-effort profile. It is not
  a baseline feature. Do not promise it on the box.

---

## 3. Language allocation

Use one language per problem. Do not rewrite working C for style.

| Area | Language | Reason |
|---|---|---|
| Bootloader glue, early arch init, ABI trampolines | C + small asm | Must match the boot and ABI rules exactly. No runtime allowed. |
| FreeBSD kernel patches, drivers | C | Kernel ABI and upstream review. |
| Rust-for-FreeBSD modules, net filter, crypto helpers | Rust | Memory safety in parsers and packet paths. |
| aegis-fw daemon | Rust, std only | No GC, small binary, easy audit. Needs a pf backend on FreeBSD. |
| aegis-id, aegis-audit, secret handling | Rust | Untrusted input, no UB, strong types. |
| aegis-pkg transaction engine | Rust | Correctness under conflict; fast dependency solving. |
| aegis-netmon, packet capture tooling | Rust (pcap on FreeBSD) | Safe parsing. eBPF is Linux-only. |
| Desktop shell, settings, store UI | TypeScript + Rust (Tauri) | Fast UI work, small binary, shared web skills. |
| Compositor and window manager | Rust (smithay) + C for HW paths | Safety in the protocol surface, control over latency. Wayland on FreeBSD is limited; X11 fallback. |
| CLI tools (aegis-info, aegis-ctl) | Go | Fast to ship, static binaries, good concurrency. |
| Installer UI, first-boot wizard | TypeScript | Same design system as the shell. |
| Build system, image assembly, CI | Python + Bash | Existing FreeBSD tooling (poudriere, release.sh). Not for shipped daemons. |
| Cyber suite wrappers and profiles | Go + Bash | Thin, auditable, upstream tools untouched. |
| Shaders, animations | WGSL / GLSL | GPU native. |
| Firmware update glue | Rust | fwupd client integration. |

Rules: no Python in a boot path, no Bash in a network data path, no C++ in a
new security service, no unsafe Rust without a // SAFETY: comment.

---

## 4. The four detection layers

AEGIS Core detects threats with four layers. Together they catch unknown
threats past attack #1000, because they watch behavior, not signatures.

Layer 1 — Behavioral (catches unknown threats)

Watch what code does: process hollowing, mmap(PROT_EXEC), ptrace abuse, mass
file encryption bursts, C2 beacons, hidden modules, privilege escalation,
cross-view diffing (hidden process, file, socket).
Catches attack #1001 automatically because it is behavior, not a signature.

Layer 2 — Anomaly / ML-lite (on-device, no cloud)

Baseline normal per user, process, and host. Score deviations. Retrain on-device
from own telemetry.
Adapts to novel patterns without waiting for a rule.

Layer 3 — Threat-intel loop (safe updates)

Signed IOC and rule feeds (YARA-X, behavioral rules, MITRE ATT&CK mapping).
Auto-update with rollback on false positives. Works offline, syncs when online.
New attack #1001 gets a rule within hours globally.

Layer 4 — Containment + rollback (limits blast radius)

On detection: Capsicum-jail the process, ZFS snapshot freeze, egress block,
alert the user. Instant rollback to the last-good snapshot.
Even if detection is late, damage is contained and reversible.

### 4.1 How the layers connect

```
  raw events (audit, dtrace, MACF)
        |
        v
  +----------------+     +----------------+     +----------------+
  | Layer 1        | --> | Layer 2        | --> | Layer 3        |
  | Behavioral     |     | Anomaly/ML     |     | Threat intel   |
  +----------------+     +----------------+     +----------------+
        |                      |                      |
        +----------+-----------+----------+-----------+
                   |                      |
                   v                      v
            +--------------+       +--------------+
            | Layer 4      |       | Override     |
            | Containment  |       | engine       |
            +--------------+       +--------------+
                   |                      |
                   v                      v
            hash-chained audit log (every action)
```

Every action from every layer and from the override engine is written to the
hash-chained audit log. The log is tamper-evident.

### 4.2 AEGIS Core components

- Behavioral engine (dtrace + MACF + audit pipeline)
- Anomaly engine (per-host baseline, on-device retraining)
- Intel engine (signed feeds, rollback on false positive)
- Containment engine (Capsicum jail, ZFS freeze, egress block, rollback)
- Override engine (the three-tier model — see section 5)
- Tamper-evident hash-chained audit log for every action

---

## 5. The three-tier override model (Titanium core)

This is what makes it "Titanium": not unbreakable, but transparently breakable
by design.

| Tier | Name | What it means | Example |
|---|---|---|---|
| Green | HARDENED (default) | Full security on. Best for 95% of use. | EDR on, deny-all network, full crypto |
| Yellow | CONTROLLED OVERRIDE (user-initiated, audited) | User loosens a specific control for a specific app, process, or time, with explicit consent, hash-chained log, auto-expiry, and one-click rollback. | "Allow this app to use network for 1 hour" / "Disable EDR for this game" |
| Red | BREAK-GLASS (emergency, requires 2FA + reason + audit) | User fully disables a security control. Logged permanently, notifies the user, can be reverted, requires a written reason. | "Disable firewall entirely (reason required, logged, 2FA)" |

Every security control has a documented, audited, reversible override. Controls
without an override are not shipped.

Override engine rules:

- Every override is hash-chained in the audit log.
- CONTROLLED overrides auto-expire (default 1 hour, max 24 hours).
- BREAK-GLASS requires 2FA and a written reason (min 10 chars).
- One-click rollback is always available.
- The Override Manager panel in AEGIS Shield shows, revokes, and audits every
  override.
- Overrides never weaken crypto or the boot chain. Those are not overridable.

See docs/OVERRIDE.md for the full guide.

---

## 6. AEGIS Shield — GUI control panel

Working panels, no stubs:

- Dashboard
- Threats / Quarantine
- Firewall (pf visual editor)
- Encryption manager
- App Permissions (capability consent)
- Network Monitor
- Integrity / veriexec
- Incident Log (exportable to SIEM)
- Override Manager (the three-tier model — see, revoke, audit every override)
- Signed OTA Updates with rollback

---

## 7. Crypto stack (real, audited-style, PQ-ready)

- At rest: ZFS AES-256-GCM + Argon2id keys + TPM keystore
- In transit: WireGuard ChaCha20-Poly1305 + hybrid X25519+Kyber-768
- Integrity: BLAKE3 + Ed25519 on every transfer
- Encrypted swap, no crash dumps (or encrypted), memory zeroing on free
- Constant-time verification on all crypto paths
- Honest doc: docs/CRYPTO.md (planned) explaining what is protected and what
  is not (e.g., we protect against X, not against hardware backdoors)

Honest limit: full AEAD (AES-256-GCM, ChaCha20-Poly1305) via library API is
tracked for Phase 4. Today aegis-crypt wraps the system's audited OpenSSL.

---

## 8. Hardware tiers

| Tier | RAM | CPU | Target experience |
|---|---|---|---|
| Nano | 256-512 MB | 1 core, ARMv7/x86 | TUI + kiosk shell, no Android, no browser |
| Lite | 1-2 GB | 2 cores | Full desktop, one browser tab set, no Android |
| Standard | 4-8 GB | 4 cores | Desktop + Linux compat on demand |
| Workstation | 16-64 GB | 8+ cores | Dev containers, VMs, GPU compute |
| Server | 64 GB-TB | Many cores | Headless, zero-trust fabric, audit |
| Mobile | 4-12 GB | ARM64 SoC | Touch shell, Android via compat profile |
| Pi | 1-8 GB | ARM64 (Pi 3/4/5) | Desktop or server, light workload |

Build gates per tier (CI must fail if exceeded): idle RAM, cold boot time, ISO
size, installer time, battery idle drain (mobile).

Performance budgets (enforced):

- Boot to desktop < 4 s
- Idle RAM < 350 MB
- ISO < 1.5 GB
- AEGIS Shield 60 fps
- EDR < 2% CPU idle

---

## 9. Repository layout (target)

```
aegis-os/
  kernel/            # K1-K2 patch set, configs per profile, signing
  src/aegis-fw/      # enterprise firewall daemon (Rust)  (exists)
  src/aegis-core/    # inner security layer (Rust)         (exists)
  src/aegis-crypt/   # crypto helper (Rust)                (exists)
  src/aegis-id/      # workload identity (Rust)            (planned)
  src/aegis-pkg/     # pkg/ports transaction engine (Rust) (planned)
  shell/             # compositor + shell (Rust/TS)        (planned)
  installer/         # live installer                     (planned)
  branding/          # logo, boot, tokens                 (exists)
  config/            # shipped defaults, profiles         (exists)
  packages/          # metapackages and desktop entries    (exists)
  docs/              # this blueprint, roadmap, threat model, ADRs
  tests/             # compatibility corpus, security gates, benchmarks
  scripts/           # build and image assembly
  preview/os/        # interactive OS preview (HTML)       (exists)
```

---

## 10. Engineering rules (non-negotiable)

1. No stubs. No TODOs. No placeholders. Every menu item -> working path.
   Every daemon -> tested. Every rule -> exercised.
2. Reproducible builds only. make twice -> identical bytes.
3. Zero-trust defaults. Deny-all network/USB/capabilities until granted.
4. Least privilege. Capsicum on every daemon.
5. Every action audited in hash-chained log.
6. Performance budget enforced (section 8).
7. Security gates per module: threat model -> static analysis (CodeQL/scan-build)
   -> fuzzing (AFL++/libFuzzer) -> red-team -> sign-off.
8. Adaptive loop mandatory: on-device retraining + signed intel updates +
   FP rollback. Static rules alone = failure.
9. Override path mandatory: every security control must have a documented,
   audited, reversible override (three-tier model). Controls without override =
   failure.
10. Legit-user test mandatory: every security feature must pass a "can a real
    user still get work done?" test.
11. Honesty gate: if a feature cannot be verified, it is NOT claimed.
    LIMITS.md lists it.
12. Phased delivery — each phase fully working before the next.
13. No backdoor class is a free win — every one of the 5 classes has a dedicated
    subsystem + test case + LIMITS.md entry.
14. Override cannot disable logging — behavioral telemetry, audit logs, and
    canaries stay on regardless of override state.
15. Root is not silent — every privileged action is logged, and sensitive actions
    require dual approval or break-glass audit.
16. Attest or refuse — if TPM attestation fails, OS refuses to unlock secrets and
    enters safe mode. No silent degradation.
17. Rust-first — #![forbid(unsafe_code)] everywhere possible; unsafe requires
    written justification + dual human review.
18. Fuzz before ship — every parser fuzzed 1e9 execs, 0 crashes, before phase
    sign-off.
19. Human review mandatory — every line in the security path reviewed by a human
    before shipping. AI cannot self-approve.
20. LIMITS.md must honestly document each of the 5 backdoor classes, what is
    defended, what is not, and how to break on purpose safely.

---

## 11. Security claims and how to test them

| Claim | Test |
|---|---|
| Default-deny network | Boot fresh image, run nmap from another host. Zero open ports except declared ones. |
| MAC enforced | Load a test profile that denies /etc/master.passwd, confirm denial, confirm audit record. |
| Verified boot | Flip one byte in the kernel, confirm boot refusal and a clear user message. |
| Encrypted disk | Remove disk, mount on another machine. No plaintext. |
| Signed updates | Serve a tampered package from a mirror. Update must refuse and alert. |
| No telemetry | Packet capture for 24 hours on an idle system. Zero outbound flows except NTP and update checks. |
| Sandboxed services | Every network service runs in a jail with a documented ruleset. |
| Override audited | Trigger each override tier; verify hash-chained log entry and one-click rollback. |

---

## 12. Auto-update and auto-patch

- aegis-update runs on a timer. It checks signed TUF metadata, verifies
  packages, applies updates, and rolls back on failure (A/B image).
- Kernel auto-patch: a separate aegis-kpatch service watches FreeBSD security
  advisories and applies binary kernel patches without a reboot when safe.
  Reboot-required patches are staged and applied on next boot.
- No telemetry. Update checks are the only scheduled outbound traffic.

---

## 13. AEGIS AI (assistant)

- Built-in assistant, like Siri, available from the dock, Spotlight and menu.
- Uses a public AI API (no account required in preview). Production routes
  through a privacy-preserving proxy; no user data is stored.
- Runs in a sandboxed service with no access to user files unless granted.
- Professional icon and branding (not a joke icon).

---

## 14. UI/UX

- Wayland where supported, X11 fallback on FreeBSD. One compositor (aegis-shell)
  for desktop and mobile.
- Design tokens in one file (branding/tokens.json) consumed by the shell, the
  installer, the website, and the boot screen. No divergent colors.
- Animation budget: 16 ms frame on Lite tier, 60 fps target, all motion driven by
  CSS/WGSL and paused when the window is not visible. prefers-reduced-motion
  honored everywhere.
- Mobile: same shell, one-hand layout under 600 px width, 48 px touch targets.
- Boot: firmware -> signed kernel -> boot splash -> compositor. The HTML welcome
  screen in branding/boot/welcome.html is the web/kiosk version of the same
  visual language.

---

## 15. Phases

See docs/ROADMAP.md. Each phase has an exit gate. Do not start the next phase
until the gate passes in CI on real hardware.

- P1 hardened base + signed boot chain + ARCHITECTURE.md + THREAT_MODEL.md +
  LIMITS.md + OVERRIDE.md
- P2 AEGIS Core (4 layers) + override engine + test harness + first 200 attack
  cases passing
- P3 AEGIS Shield GUI (all panels including Override Manager working)
- P4 crypto stack + constant-time verification + PQ handshake test
- P5 red-team hardening + 1000+ matrix + novel-attack report + reproducibility
  proof + legit-user workflow tests

---

## 17. Backdoor-hardening subsystems (5)

Each backdoor class has a dedicated subsystem. All five are required; a class

without a subsystem is a gap.

17.1 AEGIS Override Engine (class B1) — src/aegis-core/override_engine.rs

- 3 tiers: HARDENED / CONTROLLED / BREAK-GLASS.
- Informed consent, reason min 20 chars, scope per app/process/device, time-box
  (max 24h, default 1h), auto-expiry, one-click rollback.
- Global disable = BREAK-GLASS only (2FA + reason + permanent audit).
- Behavioral logging stays on under override (rule 14).
- Auto-quarantine on danger-list actions (mass file ops, beacons, priv esc,
  kernel module load) even under override.

17.2 AEGIS Assume-Breach Mode (class B2) — src/aegis-core/assume_breach.rs

- Compartmentalization: Capsicum jails; 7 compartments.
- Privilege separation: only kernel compartment holds root.
- TPM 2.0 attestation + sealed secrets + tripwires (file/process/beacon).
- External SIEM export (syslog+tls/https).
- Kernel memory zeroed on free.

17.3 AEGIS Audited Root (class B3) — src/aegis-core/audited_root.rs

- Roles: user / operator / security officer. Separation of duties.
- Dual approval for sensitive actions (install module, modify boot, disable
  audit, export secrets, disable firewall, add admin).
- WORM hash-chained audit log, TPM-signed entries.
- Canary admin accounts/modules/files -> high-severity alert on touch.
- User-visible privileged action feed.

17.4 AEGIS Attest (class B4) — src/aegis-core/attest.rs

- TPM 2.0 measured boot: PCR compare against signed reference.
- Attestation failure -> secrets locked + safe mode + loud alert (no silent
  degradation).
- Firmware updates must be signed by vendor.
- Secure Boot + BIOS password mandated; hardware-key boot unlock.
- Memory encryption (SME/SEV/TME) where hardware supports it.

17.5 AEGIS Code Integrity (class B5) — src/aegis-core/code_integrity.rs

- Rust-first: #![forbid(unsafe_code)] in every crate; unsafe needs written
  justification + dual human review.
- Mandatory fuzzing: 1e9 execs, 0 crashes before phase sign-off.
- Static analysis gate: CodeQL/clippy/scan-build/cargo-audit/cargo-deny with
  zero warnings in security path.
- cargo-vet for dependencies; SBOM per release.
- Human review mandatory for security path; AI cannot self-approve.
- Red-team + bug bounty.

## 18. Security tool stack (integrated)

Tools are integrated by role. Skipped items are listed to avoid bloat/conflict.

Firewall: pf (only; no ipfw/nftables mix). IDS/IPS: Suricata (server essential,

desktop optional), Zeek (server). Malware: YARA-X + ClamAV (no redundant AV

engines). Rootkit: rkhunter + chkrootkit (lightweight). Integrity: AIDE. EDR/HIDS:

Wazuh agent+manager (core of Shield). Visibility: osquery. Hardening audit: Lynis.

Forensics: Volatility 3 (incident response only). Network: Suricata, Zeek,

CrowdSec, fail2ban, ntopng (server UI), tshark, Unbound (DoH/DoT), Nmap,

Nuclei (audit). Crypto: LibreSSL, libsodium, Ring, RustCrypto, age, GnuPG,

HashiCorp Vault (server), SOPS, Sigstore/cosign. Auth: PAM, FIDO2/libfido2,

YubiKey tools, Authelia/Keycloak/FreeIPA/OpenLDAP (server). SIEM/logging:

Wazuh, rsyslog, Fluent Bit, osquery, Elastic/Graylog (server only). Supply

chain: cargo-audit, cargo-vet, cargo-deny, Trivy, Grype, Syft, CodeQL, Semgrep,

AFL++, cargo-fuzz, Miri, KLEE. Anti-AI: CrowdSec, pf rate limits, fail2ban,

GeoIP, honeypots (server), tarpitting, PoW challenges (web), on-device anomaly

ML (scikit-learn/ONNX in AEGIS Core), Suricata ML rules, Zeek ML scripts.

Skipped to avoid bloat/conflict: multiple firewalls (pf only); multiple AV

engines (ClamAV+YARA only); Elastic on desktop (Wazuh agent only); Falco/Tracee

on FreeBSD (use dtrace+OpenBSM); cloud-dependent tools; abandoned projects

(old OSSEC, Snort 2); root-everywhere tools; duplicate SIEMs (Wazuh only).

## 19. Honest marketing

No claim of "zero bugs", "native Android", "native deb/rpm", or "unhackable".
Every claim has a test or it is removed. Limits are documented in LIMITS.md.

## 20. Cloud runtime (v5)

A cloud instance is a FreeBSD VM. It is not a container. The same four Rust
daemons, pf rules and jails run on the VM. The cloud layer only adds image
lookup, first-boot setup and metadata.

```
Official FreeBSD AMI (SSM lookup)
  -> EC2 instance, IMDSv2, encrypted EBS
  -> cloud-init
       -> fetch AEGIS bundle over HTTPS
       -> check SHA-256 (fail closed)
       -> extract, install binaries
       -> aegis-profile-setup.sh <profile>
       -> write /etc/aegis/cloud.conf
  -> pf default deny, jails, Wazuh, CrowdSec, Suricata
  -> Cloudflare Tunnel for public apps (no inbound port)
```

AWS EC2 is the tested design target. Other providers need a FreeBSD image and
the same bundle path. ECS, EKS, Fargate, Lambda and Cloud Run cannot host
AEGIS-OS because they require a Linux kernel. Docker is not native; Linux
containers run in a Linux bhyve guest on the Server or Enterprise profile.

See `docs/CLOUD.md` and `deploy/cloud/aws/`. Runtime cloud status is NOT RUN
until boot, network and external scan evidence exists.
}