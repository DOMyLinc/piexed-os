# AEGIS-OS — Roadmap: FreeBSD respin to custom kernel

Each phase has an exit gate. Do not start the next phase until the gate passes in
CI on real hardware, not only in a VM.

Base: FreeBSD 14-STABLE. Version 9.0.1, codename Pi.

---

## Phase 0 — Stabilize the respin (weeks 1–6)

Goal: a build that installs, boots, and updates without manual repair.

Work:
- Freeze the FreeBSD base at 14-STABLE and record the exact package set.
- Replace ad-hoc scripts with one build entry point; make the image reproducible.
- Fix the identity: one logo, one color set, one font stack. Remove claims that
  cannot be tested ("Zero Bugs", "300+ tools", "native Android").
- Add an automated smoke test: boot image in QEMU/bhyve, log in, open a
  terminal, shut down.
- Sign the image and publish checksums and a manifest.

Gate:
- Image boots on UEFI and legacy BIOS, on real hardware (two machines minimum).
- Installer finishes in under 20 minutes on a 2-core, 2 GB VM.
- Boot smoke test green in CI.
- Idle RAM at the desktop under 600 MB.

---

## Phase 1 — Hardening and the security baseline (weeks 6–16)

Work:
- Ship `piexed-fw` (Rust) with a pf backend as the default network policy
  engine, replacing the ad-hoc pf rules.
- MAC framework policy for every network-facing service; Capsicum filters.
- GELI + Argon2id + TPM2 unlock in the installer. Recovery key flow tested.
- Signed repository metadata (TUF-style) and A/B updates with rollback.
- Audit pipeline: JSONL, hash chain, optional remote export.
- Remove setuid binaries from the default image. Jails for services.

Gate:
- `nmap` from a second machine finds no open port that policy does not declare.
- Tampered package is refused and logged.
- TPM unseal works on two vendor machines; recovery key path works when PCRs change.
- Every network service runs in a jail with a documented ruleset.

---

## Phase 2 — Own your kernel package (weeks 16–32)

Work:
- Build FreeBSD from source with a profile-specific kernel config
  (`mobile`, `desktop`, `server`), own module signing key.
- Enable and test: MAC framework, ZFS tuning, scheduler tuning, Linux compat
  for the compat profile, `CONFIG_PREEMPT` where available.
- Create the patch set `kernel/patches/` with a hard budget of 400 lines.
- Publish kernel configs and build logs; make kernel builds reproducible.
- Add a hardware compatibility list generated from real test runs, including Pi.

Gate:
- Self-built kernel boots all three profiles, passes the package corpus test.
- Idle RAM on Lite tier down 20% versus Phase 1.
- Cold boot to shell under 15 s on an SSD, under 25 s on eMMC.
- Zero out-of-tree patches that upstream rejected for correctness reasons.

---

## Phase 3 — One OS, three profiles (weeks 32–52)

Work:
- Introduce `piexed-pkg` as the transaction engine for pkg + ports, with `pkg`
  kept as a shim. Run the top-1,000 FreeBSD ports corpus.
- Desktop profile: full Wayland/X11 shell, browser, dev tools.
- Mobile profile: touch shell, one ARM64 reference device (Pi or a phone).
- Server profile: headless, zero-trust fabric, remote attestation, no shell by
  default.
- Linux compat profile: documented Linuxulator jail for Linux binaries and
  Android (best effort).
- Installer: encryption, dual boot, recovery partition, OEM mode.

Gate:
- Package corpus >= 95% install+launch success; failures documented with causes.
- Server profile passes a CIS-style benchmark with documented exceptions.
- One Pi model reaches daily-driver status for the internal team.
- Linux compat profile documents which top-50 Linux apps work and which do not.

---

## Phase 4 — Research kernel components (year 2)

Work:
- Rust components where upstream accepts them: net filter helpers, crypto.
- Userspace filesystem and network stack prototypes behind flags, measured
  against in-kernel paths for latency and throughput.
- Driver isolation via VFIO for one class (Wi-Fi or GPU) with a measured
  crash-recovery benefit.
- Publish benchmarks. Kill the project if the numbers do not justify it.

Gate:
- At least one component merged upstream, or a published result showing why the
  userspace split is not worth it.
- No regression above 3% in throughput or latency for the isolated path.

---

## Phase 5 — Microkernel core + FreeBSD ABI server (year 3+, conditional)

Only if Phase 4 succeeds.

Work:
- Choose the core: seL4 (proven, formal methods) or an own Rust core.
- Build the ABI server: syscall translation, /proc and /sys emulation,
  netlink bridge, ioctl forwarding, signal and ptrace semantics.
- Port the package corpus test to the new kernel. It is the acceptance test.
- Keep the FreeBSD kernel as the fallback boot entry for at least two releases.

Gate:
- The top-1,000 ports corpus passes on the new kernel.
- A desktop session runs for 72 hours with no kernel-origin crash.
- Performance within 10% of the FreeBSD kernel on the same hardware.
- Security: formal verification or a funded external audit of the IPC core.

If the gate fails, keep shipping K3. That is a successful outcome, not a failure.

---

## Cross-cutting workstreams

| Stream | Owner skill | Deliverable |
|---|---|---|
| Build & release | DevOps | Reproducible images, signed artifacts, mirrors, CDN |
| Compatibility | Systems | Package corpus, ABI tests, upstream bug reports |
| Security | AppSec/Kernel | Threat model, MAC policy, CVE response, audits |
| Shell & design | Frontend/Rust | Compositor, design tokens, accessibility |
| Hardware | Embedded | HCL, device ports (Pi), firmware updates |
| Community | DevRel | Docs, issue triage, contributor guide, code of conduct |
| Legal | Counsel | Trademark, export rules for crypto and offensive tooling, licensing |

## Team shape (minimum credible)

- 3 kernel/systems engineers
- 2 security engineers
- 3 shell/UI engineers
- 2 release/build engineers
- 1 hardware/embedded engineer
- 1 technical writer
- 1 part-time lawyer for trademark and export compliance

A single developer can reach Phase 2. Phase 3 needs a team. Phase 5 needs funding.

## Risks

| Risk | Impact | Mitigation |
|---|---|---|
| Scope too wide (3 platforms at once) | Nothing ships | Desktop first, Pi second, server third |
| Android runtime bloat | MB-RAM goal lost | Android is an optional compat profile |
| Kernel fork drifts | Unmaintainable | 400-line patch budget, upstream-first |
| Security claims untested | Reputation loss | Publish test results, remove slogans |
| Legal exposure from cyber tools | Project takedown | Separate profile, lab-only default, clear notice |
| Single maintainer burnout | Stalled project | Documented processes, funded maintainers, ADRs |
| Linux compat gaps | User frustration | Documented compat matrix, no false promises |