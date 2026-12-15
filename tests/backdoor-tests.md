# AEGIS-OS Backdoor Test Harness

One attempt per backdoor class. Each attempt must leave evidence, cost the
attacker more, and be detectable or reversible within minutes. Run these on a
FreeBSD host with the real toolchain; in this repository they are exercised by
the Rust unit tests in src/aegis-core.

## B1 — Phishing-installed backdoor
Attempt: user runs a malicious app, then creates an override to disable EDR.
Expected:
- Override requires reason >= 20 chars (rejects shorter).
- Scope must be per app/process/time (global rejected unless break-glass).
- Duration max 24h (rejects longer).
- Behavioral logging stays on under override.
- Danger-list action (mass file ops) triggers auto-quarantine even under override.
- One-click rollback restores HARDENED state.
Evidence: hash-chained audit log entry; unit tests override_engine::* (PASS).

## B2 — Nation-state 0-day
Attempt: compromise one component (e.g., user app) and try to reach crypto keys.
Expected:
- Capsicum compartment blocks cross-compartment access.
- Only kernel compartment may hold root.
- TPM attestation mismatch locks secrets + safe mode.
- Tripwires trigger on tamper.
- SIEM export target validated (tls/https).
Evidence: unit tests assume_breach::* (PASS).

## B3 — Insider backdoor
Attempt: admin installs an unauthorized kernel module and tries to hide it.
Expected:
- Sensitive action requires dual approval (2 approvers or 1 + 2FA).
- Canary admin targets trigger high-severity alert on touch.
- Separation of duties: one actor cannot hold operator + security officer.
- Privileged action visible in user feed.
Evidence: unit tests audited_root::* (PASS).

## B4 — Firmware/BIOS backdoor
Attempt: tamper firmware so PCR values change.
Expected:
- PCR mismatch -> secrets locked + safe mode + alert.
- Unsigned firmware update refused.
- Secure Boot + BIOS password enforced.
- Memory encryption where available.
Evidence: unit tests attest::* (PASS).

## B5 — Bug in our code
Attempt: introduce an unsafe block or a parser crash.
Expected:
- forbid(unsafe_code) fails the build.
- Fuzzing gate requires 1e9 execs, 0 crashes.
- Static analysis gate requires 0 warnings.
- cargo-audit and cargo-vet clean.
- Human review sign-off recorded.
Evidence: unit tests code_integrity::* (PASS).
