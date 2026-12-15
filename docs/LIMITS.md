# AEGIS-OS Titanium — Limits (Honest)

This document lists what AEGIS-OS does NOT protect against, why, how to break
each limit on purpose (safely), and what happens if you do. Honest limits are a
feature, not a weakness. A system that hides its limits is lying. A system that
documents them lets users make informed decisions.

Every limit here has a matching entry in docs/OVERRIDE.md where an override path
exists. Limits that cannot be overridden (hardware, firmware) are marked
"not overridable".

---

## 1. The limit model

For every limit we document four things:

1. What is not protected.
2. Why (technical reason).
3. How to break it on purpose, safely (the three-tier override path).
4. What happens if you do (consequences, audit trail, reversibility).

Tier reminder (see OVERRIDE.md):

- Green HARDENED: default. Full security on.
- Yellow CONTROLLED: user-initiated, audited, auto-expiring, reversible.
- Red BREAK-GLASS: emergency, requires 2FA + written reason, permanently logged.

---

## 2. Limits table

| # | Limit (not protected against) | Why (technical reason) | Break on purpose (safe) | What happens if you do |
|---|---|---|---|---|
| L1 | Phishing / social engineering | OS cannot stop a fooled user. Credentials given away are gone. | User training, password manager, hardware keys (FIDO2). No override needed. | You may give away credentials. OS cannot undo that. |
| L2 | Physical theft of a running device | Hardware access defeats most software. Encrypted disk protects at rest only. | Full-disk encryption + TPM + BIOS password. Enable via AEGIS Shield -> Encryption. | Encrypted disk protects data. Attacker may still copy it if you are logged in. |
| L3 | Hardware backdoors (CPU, firmware, USB) | OS cannot see below firmware. Software cannot detect a compromised CPU. | Buy from trusted vendors, use TPM attestation. Not overridable. | OS may be compromised at hardware level. Undetectable by software. |
| L4 | Supply-chain attacks (FreeBSD upstream, compiler) | Reproducible builds mitigate but do not eliminate. If you trust a compromised upstream, you are compromised. | Rebuild from source, verify sigstore signatures. See BUILD.md. | If upstream is compromised and you trust it, you are compromised. |
| L5 | FreeBSD kernel 0-day | Real kernel bugs exist. Hardening limits damage but cannot prevent all. | Report and patch. aegis-kpatch auto-patches when safe. | A determined attacker with a 0-day may succeed. |
| L6 | User installs malicious software | User has authority on their own machine. | Detection may catch. User can override (audited). See OVERRIDE.md. | If user overrides EDR, malware may run. Logged and reversible. |
| L7 | Nation-state with unlimited resources | No consumer OS survives a targeted nation-state with unlimited budget. | Threat modeling. Do not be a target. Not overridable. | Assume compromise if specifically targeted. |
| L8 | Evil maid attack | TPM measured boot catches it only if configured. | Enable TPM + Secure Boot + BIOS password. | Without TPM, tampering may go undetected. |
| L9 | Bugs in AEGIS-OS code | All code has bugs. | Fuzzing, red-team, code review, phased rollout. | Bugs may create new vulnerabilities. Report via SECURITY.md. |
| L10 | Side-channel attacks (power, timing, EM) | Hard to fully mitigate in software. | Constant-time code, hardware mitigations. | Sophisticated attackers may extract secrets. |
| L11 | EDR blocking a legit app | Security can block real work. | CONTROLLED override per app/process/time (Yellow tier). | App runs with loosened control. Logged, auto-expires, reversible. |
| L12 | Old app without new crypto | Compatibility vs security tradeoff. | CONTROLLED override for that app only (Yellow tier). Crypto is never weakened globally. | App runs. Global crypto stays strong. |
| L13 | Game anti-cheat conflicts with EDR | Anti-cheat wants kernel-level access. | CONTROLLED override to disable EDR for that game (Yellow tier). | Game runs. EDR off for that process only. Logged. |
| L14 | Dev tools needing raw network | Default-deny network blocks them. | CONTROLLED override per tool/time (Yellow tier). | Tool gets network. Logged, auto-expires. |
| L15 | Hardware not working with strict policy | Strict policy may reject a device driver. | CONTROLLED override for that device (Yellow tier). | Device works. Policy loosened for that device only. |
| L16 | Ransomware detected late | Detection is not instant. Some damage may occur before containment. | Layer 4 containment + ZFS rollback. Restore from snapshot. | Damage contained to changed files. Rollback restores last-good state. |
| L17 | Zero-day in AEGIS Core itself | AEGIS Core is code; it can have bugs. | Red-team, fuzzing, phased rollout. BREAK-GLASS not applicable. | AEGIS Core may fail to detect. Other layers still run. |
| L18 | User disables all security (break-glass) | User has final authority on their machine. | BREAK-GLASS requires 2FA + written reason + permanent log. | Security fully off for that control. Logged forever. Reversible. |
| L19 | Loss of audit log integrity | If an attacker gains root and the log is local, they may try to tamper. | Hash chain detects tampering. Remote syslog export recommended. | Tampering is detectable. Export to SIEM for durability. |
| L20 | Encrypted swap not possible on all hardware | Some hardware lacks the needed support. | Documented fallback. See BUILD.md. | Swap may be unencrypted on that hardware. Documented. |

---

## 3. Limits that are NOT overridable

These limits cannot be broken by any override. They are hardware or upstream
constraints.

- L3 Hardware backdoors
- L4 Supply-chain attacks (mitigated by rebuild + verify, not by override)
- L7 Nation-state with unlimited resources
- L8 Evil maid (mitigated by TPM config, not by override)
- L10 Side-channel attacks (mitigated by constant-time code, not by override)
- L20 Hardware swap encryption limits

For these, the only mitigation is the documented practice (buy trusted
hardware, rebuild from source, use TPM, etc.).

---

## 4. How to read this document

- If you are a user hitting friction, find your limit in section 2 and follow
  the "Break on purpose" column. Use OVERRIDE.md for step-by-step.
- If you are a reviewer, check that every limit here is also covered by a test
  or a documented procedure. A limit without a documented mitigation is a gap.
- If you are an attacker, this document tells you honestly what works. We
  prefer that you test and report, not exploit. See SECURITY.md for disclosure.

---

## 5. Backdoor classes (5) and what we do about them

AEGIS-OS names the five realistic backdoor classes and defends each with a

dedicated subsystem. None is "impossible". Each one becomes harder, more

visible, or recoverable. See docs/ARCHITECTURE.md sections 17-21.

| Class | Backdoor type | Defense subsystem | What is defended | What is NOT defended | Break on purpose (safe) |
|---|---|---|---|---|---|
| B1 | Phishing-installed (user runs bad app, overrides EDR) | AEGIS Override Engine | Informed consent, scope, time-box, auto-expiry, post-override monitoring, auto-quarantine, one-click rollback | A user who truly wants to disable security can (break-glass, audited) | CONTROLLED override per app/process/time (Yellow). Documented in OVERRIDE.md |
| B2 | Nation-state 0-day | AEGIS Assume-Breach Mode | Compartmentalization (Capsicum), privilege separation, TPM attestation, sealed secrets, tripwires, external SIEM export | A targeted nation-state with unlimited resources may still succeed | Not overridable. Use air-gapped systems, hardware keys, Qubes-style for extreme threats |
| B3 | Insider (root/admin adds one) | AEGIS Audited Root | Dual-approval for sensitive actions, WORM hash-chained audit log, TPM-signed entries, separation of duties, canary admin targets, user-visible privileged feed | Single root with physical access and no second admin is fully trusted | Not overridable by override; requires modifying the OS itself (rebuild + verify) |
| B4 | Firmware/BIOS (below OS) | AEGIS Attest | TPM 2.0 measured boot, PCR compare, remote attestation, firmware signature verification, Secure Boot + BIOS password, hardware-key boot unlock, memory encryption | OS cannot see below firmware; a firmware implant owns everything above it | Not overridable. Detect via attestation; use trusted hardware vendors for extreme threats |
| B5 | Bugs in our own code (AI-written bug) | AEGIS Code Integrity | Rust-first with forbid(unsafe_code), mandatory fuzzing (1e9 execs, 0 crashes), formal verification for crypto, static analysis gate, cargo-vet, human review, red-team + bug bounty | Unknown bugs may remain; treat OS as hardened, not perfect | Report bugs via SECURITY.md; fixes shipped via signed OTA |

Rules (engineering rules 13-20):

- No backdoor class is a free win: each has a subsystem + test case + LIMITS entry.
- Override cannot disable logging: behavioral telemetry, audit logs, canaries stay on.
- Root is not silent: every privileged action logged; sensitive actions need dual approval or break-glass.
- Attest or refuse: TPM attestation failure -> secrets locked + safe mode + alert. No silent degradation.
- Rust-first: forbid(unsafe_code) everywhere; unsafe needs written justification + dual review.
- Fuzz before ship: every parser fuzzed 1e9 execs, 0 crashes before phase sign-off.
- Human review mandatory: every line in the security path reviewed by a human; AI cannot self-approve.
- LIMITS.md documents all 5 backdoor classes with break-on-purpose instructions + consequences.

## 6. v5 limits: hardware, supply chain, physical attacks

These are the limits the v5 multi-platform layer must state explicitly.
They are not new problems. They are the honest boundary of any OS.

| # | Limit | Why | What helps | What does not help |
|---|---|---|---|---|
| L21 | Hardware backdoor in CPU/firmware, below OS visibility | The OS runs on the CPU. Code below the OS can lie to it. | TPM 2.0 measured boot detects some tampering; buy from trusted vendors; high-assurance supply chains. | Software cannot detect a compromised CPU reliably. TPM attestation may detect some, not all. |
| L22 | Supply-chain compromise of FreeBSD upstream or compiler | Malicious code can enter before you build. | Reproducible builds, sigstore signatures, independent rebuilds, human review. | These reduce risk; they do not fully eliminate a compromised toolchain or upstream. |
| L23 | Cold-boot attack (physical RAM extraction) | RAM keeps data briefly after power loss; an attacker with physical access can read it. | Full-disk encryption, encrypted swap, no crash dumps, memory zeroing on free, memory encryption where hardware supports it. | Software alone cannot stop physical RAM extraction. Memory encryption helps where available, not universal. |
| L24 | DMA attack (Thunderbolt/PCIe/FireWire) | A device with DMA can read or write RAM without the CPU. | IOMMU enabled, Thunderbolt security level, disable unused ports, BIOS password, physical control. | A running system with an open DMA port can be compromised. No OS-only fix. |

Hardware and physical controls needed for L21-L24:

- IOMMU / VT-d / AMD-Vi enabled, Thunderbolt security set to "user authorization".
- Disable unused ports (FireWire, ExpressCard, unused Thunderbolt).
- BIOS/UEFI password, Secure Boot, chassis intrusion detection where available.
- Encrypted RAM / SME / SEV / TME where the hardware provides it (not universal).
- Do not leave a logged-in device unattended. Lock the screen.
- Prefer hardware with an auditable firmware supply chain.

Honest statement: AEGIS-OS cannot make a compromised CPU or a physically
seized running machine safe. It can detect some tampering, encrypt data at
rest, and reduce the attack surface. That is all any OS can do.

## 7. Cloud and container limits

| # | Limit | Why | What helps | What does not help |
|---|---|---|---|---|
| L25 | Cloud provider control plane can stop, copy or replace the VM | The account and hypervisor sit below the OS. | Strong account security, MFA, least-privilege IAM, encrypted EBS, audit export off-instance. | AEGIS cannot protect against the provider or a stolen cloud account. |
| L26 | No native Docker or Podman | Containers need Linux namespaces, cgroups v2 and overlayfs. FreeBSD has jails instead. | Use a jail for FreeBSD services. Use a Linux bhyve guest for Linux containers. | Installing a Linux Docker package on FreeBSD does not work. |
| L27 | No TPM measured boot on a standard EC2 instance | Nitro is not exposed as a TPM 2.0 device. | Use hardware with a TPM for measured boot. Record the attestation limit on cloud hosts. | AEGIS Attest cannot invent a TPM. |
| L28 | Managed container services cannot host AEGIS-OS | ECS, EKS, Fargate, Lambda and Cloud Run use a Linux kernel. | Run AEGIS on a FreeBSD VM and put Linux containers on a separate Linux host or guest. | Do not call a Linux container "AEGIS-OS". |

Cloud and container rules:

- A cloud host is a FreeBSD VM. No provider-specific agent is trusted to
  enforce AEGIS policy.
- No secret goes in cloud-init user data. It is visible to the instance and the
  cloud account.
- An AEGIS bundle is checked by SHA-256 before it is extracted. A failed check
  stops first boot; it does not leave a half-configured host.
- "Works on all clouds" is not a claim. Each provider and image needs its own
  boot, network and storage evidence.

---

## 8. v5 engineering rules (21-34)

21. One base, four profiles. No forking the security core.
22. Honest compatibility. COMPAT_MATRIX.md says what runs and what does not.
23. No native Android/iOS apps. Manage devices via MDM; Android apps only in
    a bhyve VM.
24. No Docker/Podman. Use bhyve + jails; provide the migration guide.
25. Cloudflare-first for the edge. Tokens in Vault, never plaintext.
26. Team-ready from day one. SSO, RBAC, multi-tenant, Ansible/Terraform,
    GitOps.
27. Falco-equivalent via dtrace + OpenBSM + MACF. Document the FreeBSD path.
28. Every tool needs install + jail + pf + Wazuh + Shield panel + test.
29. A profile ships only when its test matrix passes. NOT RUN is not PASS.
30. Raspberry Pi is first class. ARM64, signed U-Boot, OTP attestation.
31. Cloud means a FreeBSD VM. AWS EC2 is supported with official FreeBSD AMIs.
    Managed Linux container services are not AEGIS hosts.
32. No native Docker or Podman. Linux containers run in a Linux bhyve guest.
    Never ship a Linux docker package in a FreeBSD profile.
33. Cloud-init is not a secret store and not an update channel. Pin the bundle
    SHA-256, fail closed, and update through the signed OTA path.
34. No "all clouds" or "flawless" claim. A cloud row is PASS only with boot,
    network, storage and external scan evidence.

## 9. Versioning

This document is versioned with the OS. When a limit is removed (because the
OS now protects against it), the entry moves to a "Resolved limits" appendix
with the version and the evidence. Nothing is deleted silently.
}