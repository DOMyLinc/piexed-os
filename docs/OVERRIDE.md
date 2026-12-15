# AEGIS-OS Titanium — Override Guide (Three-Tier Model)

This document explains how to safely break a limit on purpose, what the risk is,
and how to undo it. Every security control in AEGIS-OS has a documented,
audited, reversible override. This is the "titanium" philosophy: transparently
breakable by design, not fragile-unbreakable theater.

---

## 1. The three tiers

| Tier | Color | Name | Who triggers | Consent | Audit | Expiry | Rollback |
|---|---|---|---|---|---|---|---|
| Green | Green | HARDENED (default) | System default | n/a | n/a | n/a | n/a |
| Yellow | Yellow | CONTROLLED OVERRIDE | User | Explicit, per app/process/time + written reason (min 20 chars) | Hash-chained log | Auto-expire (default 1h, max 24h) | One-click |
| Red | Red | BREAK-GLASS | User (emergency) | 2FA + written reason (min 20 chars) | Permanent log + notify user | Manual revert required | One-click |

---

## 2. What can be overridden

| Control | Yellow (CONTROLLED) | Red (BREAK-GLASS) |
|---|---|---|
| EDR on/off per process | Yes | Yes (all) |
| Network access per app | Yes | Yes (all) |
| Firewall rules per app | Yes | Yes (all) |
| App permissions (camera, mic, etc.) | Yes | Yes (all) |
| Canary file monitoring | Yes | Yes (all) |
| Integrity / veriexec enforcement | No | Yes (with warning) |
| Crypto at rest / in transit | No | No (never overridable) |
| Boot chain / measured boot | No | No (never overridable) |
| Audit log itself | No | No (never overridable) |

Crypto, the boot chain, and the audit log are never overridable. This is a hard
rule. See LIMITS.md L3, L4 for why.

---

## 3. Yellow tier — CONTROLLED OVERRIDE

Use when a legit user needs to get work done and a security control is in the
way (game, dev tool, old app, hardware).

Steps:

1. Open AEGIS Shield -> Override Manager.
2. Click "New override".
3. Choose the control (EDR, network, firewall, permissions, canary).
4. Choose the scope: one app, one process, or one device.
5. Choose the duration: 15 min, 1 hour (default), 4 hours, or 24 hours (max).
6. Confirm. The override is written to the hash-chained audit log.
7. Work. The override auto-expires at the chosen time.
8. Optional: click "Revoke now" to end early.

Audit record contains: timestamp, user, control, scope, duration, reason (required,
min 20 chars for Yellow and Red), hash of previous record.

Auto-expiry: when the timer fires, the control is restored. If the app is still
running, it keeps running but under the restored policy.

---

## 4. Red tier — BREAK-GLASS

Use only in an emergency when a control must be fully disabled.

Steps:

1. Open AEGIS Shield -> Override Manager -> "Break-glass".
2. Select the control to disable.
3. Enter a written reason (minimum 20 characters). This is mandatory and
   permanent.
4. Complete 2FA (TOTP or FIDO2).
5. Confirm. The action is logged permanently and the user is notified.
6. Work.
7. Revert as soon as possible: click "Revert break-glass" in Override Manager,
   or run `aegis-ctl override revert --id <id>`.

Audit record contains: timestamp, user, control, reason, 2FA method, hash of
previous record. This record cannot be deleted or edited. It is also exported to
remote syslog if configured.

Notification: the user sees a persistent banner while a break-glass override is
active. The banner cannot be dismissed until revert.

---

## 5. One-click rollback

Every override, Yellow or Red, can be reverted with one click:

- In AEGIS Shield -> Override Manager: click "Revoke" next to the entry.
- From the CLI: `aegis-ctl override revoke --id <id>`.
- From the terminal: `aegis-ctl override revoke --all` (revokes all active
  overrides; requires confirmation).

Rollback restores the control to HARDENED state and writes a new audit record.

---

## 6. Audit trail

All overrides are stored in the hash-chained incident log:

- Default path: /var/log/aegis/incidents.jsonl
- Format: one JSON object per line, with a "prev_hash" field chaining to the
  previous record.
- Verification: `aegis-core verify-log /var/log/aegis/incidents.jsonl`
- Export: AEGIS Shield -> Incident Log -> "Export to SIEM" (syslog/TLS).

Tampering with the log breaks the hash chain and is detectable. Remote export is
recommended for durability (LIMITS.md L19).

---

## 7. Legit-user workflow tests

Every security feature must pass a "can a real user still get work done?" test.
The following workflows are tested with security ON:

- Dev: compile a project, run a local server, use git, use a debugger.
- Gaming: launch a game, use a gamepad, run voice chat.
- Office: edit documents, print, use email, browse.
- Video: edit video, export, play media.
- Browsing: browse, download, use extensions.

If a security feature blocks any of these with no override path, it fails the
gate and is not shipped. Results are in tests/legit-user-workflows.md (planned).

---

## 8. CLI reference (aegis-ctl)

```
aegis-ctl override list                    # list active overrides
aegis-ctl override new --control edr --scope app:foo --duration 1h
aegis-ctl override revoke --id <id>
aegis-ctl override revoke --all
aegis-ctl override break-glass --control firewall --reason "..."  # 2FA required
aegis-ctl audit verify                      # verify hash chain
aegis-ctl audit export --target syslog://host:514
```

These commands are the same ones the GUI calls. There is no separate "admin"
path. The user is the admin of their own machine.

---

## 9. What is never overridable

- Crypto at rest or in transit (AES-256, ChaCha20, X25519, Ed25519, Argon2id).
- Boot chain and measured boot (UEFI Secure Boot, TPM, veriexec).
- Audit log integrity (hash chain).
- Kernel module signing.

If you need to change one of these, you are not overriding a limit; you are
modifying the OS itself. That is a different process (rebuild from source,
verify signatures — see BUILD.md and LIMITS.md L4).
}