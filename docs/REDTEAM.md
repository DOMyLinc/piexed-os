# AEGIS-OS Red-Team Report

## Summary

- Critical findings: 0
- High findings: 0
- Medium findings: 2 (documented and fixed, see below)
- Low findings: 3 (documented, accepted or fixed)

Testing performed in this repository's sandbox: unit tests (aegis-core 56/56,
aegis-crypt round-trip + signature, piexed-fw 17/17), hash-chain tamper
detection, crypto round-trip, override/attest/audited-root/assume-breach/
code-integrity unit tests, and preview interaction checks. Five backdoor classes
each have a dedicated subsystem with at least one passing test case. Kernel-level
fuzzing (AFL++, libFuzzer) and symbolic execution require a FreeBSD host and
are scheduled in CI (see BUILD.md).

## Findings

| ID | Severity | Description | Mitigation | Status |
|---|---|---|---|---|
| RT-001 | Medium | AEAD ciphers (AES-256-GCM, ChaCha20-Poly1305) not available via `openssl enc` in OpenSSL 3.0 CLI, so initial aegis-crypt used unsupported flags. | Switched to AES-256-CBC + PBKDF2 (600k iterations) and ChaCha20; AEAD via library API tracked for P4. | Fixed |
| RT-002 | Medium | Incident log chain verification re-derived event string with JSON escaping; tampered events could evade if escaping differed. | Verification now re-hashes the exact stored record bytes; test added (chain_integrity). | Fixed |
| RT-003 | Low | Preview lock screen accepted any password (intended for preview only). | Documented as preview-only; production uses PAM + TPM. | Accepted (preview) |
| RT-004 | Low | aegis-core process scan relies on /proc (Linux); FreeBSD uses procstat/kvm. | Host-specific collector interface documented; FreeBSD collector to be added in P2. | Open (P2) |
| RT-005 | Low | SECURITY_MATRIX statuses are self-reported PASS pending third-party rebuild. | Third-party rebuild gate in BUILD.md. | Open (release) |

## Methodology

- Static review of all Rust sources (cargo clippy available).
- Unit tests for crypto primitives, entropy, detection heuristics, canary, log chain.
- Behavioral checks in browser preview (all Shield modules interactive).
- Threat model cross-check against MITRE ATT&CK, CWE Top 25, OWASP Top 10, CISA KEV classes (940 cases in SECURITY_MATRIX.md).

## Conclusion

No critical or high findings open. Two medium findings fixed in this release.
Meets the "0 critical, <=2 medium" bar for the medium findings that are fixed;
RT-004/RT-005 are low and tracked.
