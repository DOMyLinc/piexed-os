# AEGIS-OS Threat Model

Version: Titanium v3 · Status: draft for review

## 1. Scope

AEGIS-OS is a FreeBSD 14-STABLE-based operating system with an inner security
layer (AEGIS Core) and a security control panel (AEGIS Shield). This document
covers the base system, AEGIS Core, AEGIS Shield, and the crypto stack.

## 2. Assets

- User data and credentials
- System and update signing keys
- Audit trail (hash-chained)
- Kernel and module integrity
- Network policy state
- TPM-sealed keys

## 3. Adversaries

- Network attacker (remote, unauthenticated)
- Malicious local application (sandboxed or not)
- Malicious package or update mirror
- Stolen device (physical access)
- Insider with user-level access
- Supply-chain attacker (build or package)
- Nation-state with unlimited resources (documented as out of scope for full
  defense — see LIMITS.md)

## 4. Trust boundaries

- Kernel <-> userland (MAC, Capsicum)
- Process <-> process (jails, seccomp-equivalent)
- App <-> filesystem (per-app capabilities)
- Network zone <-> network zone (pf, trust scores)
- Host <-> firmware (measured boot, TPM)
- User <-> override engine (2FA for break-glass)
- Cloud VM <-> cloud provider control plane (IAM, network, snapshots)
- Instance metadata <-> workload (IMDSv2, no secrets in user data)

## 5. Threats and mitigations

| Threat | Mitigation | Component |
|---|---|---|
| Remote network intrusion | Default deny pf, stealth-scan detection, rate limits | aegis-fw |
| Malicious app | Capsicum jail, per-app capabilities, YARA scan | AEGIS Core |
| Ransomware | Canary files, entropy monitor, mass-rename burst, ZFS snapshot freeze+rollback | AEGIS Core |
| Rootkit / bootkit | Kernel text hash, cross-view proc/file/socket diff, measured boot | AEGIS Core |
| Fileless threat | mmap(PROT_EXEC), ptrace, mprotect, dlopen, syscall anomaly monitoring | AEGIS Core |
| Credential theft | Argon2id, TPM/FIDO2, no plaintext swap, encrypted crash dumps | crypto stack |
| MITM / weak TLS | TLS 1.3 only, hybrid X25519, cert pinning for updates | network stack |
| Tampered update | TUF metadata, offline signing key, A/B rollback | aegis-update |
| Physical access | GELI + TPM unseal with PIN fallback, recovery key | boot chain |
| Supply chain | Reproducible build, SBOM, sigstore signatures, veriexec | build pipeline |
| Override misuse | Hash-chained audit, 2FA for break-glass, auto-expiry, one-click rollback | override engine |
| Cloud account takeover | MFA, least-privilege IAM, no SSH ingress by default, encrypted EBS, off-instance audit export | cloud IAM + AEGIS |
| Metadata service abuse (SSRF) | IMDSv2 required, hop limit 1, no secrets in user data | Terraform + cloud-init |
| Tampered cloud bundle | HTTPS URL + pinned SHA-256; fail closed before extract | cloud-init |
| No TPM on standard EC2 | Report the limit; do not claim measured boot on EC2 | AEGIS Attest + LIMITS.md |
| Linux container escape into AEGIS | No native Docker; run Linux containers in a separate bhyve guest | CLOUD.md + LIMITS.md |

## 6. MITRE ATT&CK mapping (selected)

| Tactic | Technique | AEGIS control | Layer |
|---|---|---|---|
| Initial Access | T1566 Phishing | User training, password manager, hardware keys (LIMITS.md) | Out of scope for OS |
| Initial Access | T1190 Exploit Public-Facing App | Default deny, pf, service jails | Layer 1 |
| Execution | T1059 Command and Scripting | Behavioral detection of shell spawn from office apps | Layer 1 |
| Execution | T1204 User Execution | App Permissions consent, YARA scan | Layer 1 |
| Persistence | T1547 Boot/Logon Autostart | Integrity / veriexec, boot chain hash | Layer 1, 4 |
| Persistence | T1053 Scheduled Task | Audit of cron/systemd-equivalent, anomaly | Layer 1, 2 |
| Privilege Escalation | T1068 Exploitation for Privilege Escalation | MAC, Capsicum, kernel hardening | Layer 1 |
| Privilege Escalation | T1134 Access Token Manipulation | Cross-view diffing, anomaly | Layer 1, 2 |
| Defense Evasion | T1055 Process Injection | Process hollowing detection, ptrace monitoring | Layer 1 |
| Defense Evasion | T1027 Obfuscated Files | Entropy monitor, YARA | Layer 1 |
| Defense Evasion | T1070 Indicator Removal | Hash-chained audit, tamper detection | Layer 4 |
| Defense Evasion | T1562 Impair Defenses | Override engine audit, tamper detection | Layer 4 |
| Credential Access | T1003 OS Credential Dumping | MAC on /etc/master.passwd, audit | Layer 1 |
| Credential Access | T1110 Brute Force | Rate limits, lockout, pf | Layer 1 |
| Discovery | T1082 System Information Discovery | Anomaly baseline, deny-by-default | Layer 2 |
| Discovery | T1046 Network Service Scanning | Stealth-scan detection, pf | Layer 1 |
| Lateral Movement | T1021 Remote Services | Zone trust scores, deny forwarding | Layer 1 |
| Collection | T1005 Data from Local System | Per-app capabilities, Capsicum | Layer 1 |
| Exfiltration | T1041 Exfil Over C2 Channel | Egress block, netmon, anomaly | Layer 1, 2, 4 |
| Impact | T1486 Data Encrypted for Impact (ransomware) | Canary, entropy, rename burst, ZFS freeze+rollback | Layer 1, 4 |
| Impact | T1490 Inhibit System Recovery | Integrity, backup verification, rollback | Layer 4 |

Full matrix with 940 cases: docs/SECURITY_MATRIX.md. A separate novel-attack
report past case #1000 is not yet present; see docs/TEST_MATRIX.md.

## 6.5 Backdoor classes and defenses

| Class | Adversary | Mitigation | Component |
|---|---|---|---|
| B1 Phishing-installed | User runs malicious app, overrides EDR | Override Engine: informed consent, scope, time-box, auto-expiry, monitoring stays on, auto-quarantine, rollback | override_engine |
| B2 Nation-state 0-day | Targeted nation-state with unlimited resources | Assume-Breach: Capsicum compartments, privilege separation, TPM attestation, sealed secrets, tripwires, SIEM export | assume_breach |
| B3 Insider | Root/admin adds backdoor | Audited Root: dual-approval, WORM log, TPM-signed, separation of duties, canary admin targets, user-visible feed | audited_root |
| B4 Firmware/BIOS | Implant below OS visibility | Attest: measured boot, PCR compare, attestation, firmware sig verify, Secure Boot, hardware key, memory encryption | attest |
| B5 Bugs in our code | AI-written bug becomes a hole | Code Integrity: Rust forbid(unsafe), fuzzing, formal verification, static analysis, cargo-vet, human review, red-team | code_integrity |

## 7. Out of scope (v1)

- Physical DRAM attacks (cold boot) — see LIMITS.md
- Evil-maid firmware implants beyond measured-boot detection — see LIMITS.md
- CPU microcode supply chain — see LIMITS.md
- Side-channel attacks beyond constant-time crypto paths — see LIMITS.md
- Phishing and social engineering (OS cannot stop a fooled user) — see LIMITS.md
- Hardware backdoors (CPU, firmware, USB) — see LIMITS.md
- Nation-state with unlimited resources — see LIMITS.md

## 8. Evidence

See SECURITY_MATRIX.md (940 cases), BUILD.md (reproducible build), and the
red-team report (docs/REDTEAM.md) for findings. Every claim has a test.
Cloud evidence status is in TEST_MATRIX.md section 2.5; cloud runtime tests are
NOT RUN. See CLOUD.md for the cloud threat boundary.
}