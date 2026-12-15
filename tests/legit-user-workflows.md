# AEGIS-OS Titanium — Legit-User Workflow Tests

Every security feature must pass a "can a real user still get work done?" test.
Security that blocks real work with no override path fails the gate and is not
shipped.

## Workflows tested (security ON)

### Dev workflow
- Compile a project (cargo build, make).
- Run a local server (python -m http.server, node).
- Use git (clone, commit, push).
- Use a debugger (gdb, lldb).
- Use an IDE (VS Code, Neovim).
Result: must pass with default HARDENED profile. Dev tools that need raw network
use a CONTROLLED override (Yellow tier).

### Gaming workflow
- Launch a game (Steam, Wine, native).
- Use a gamepad.
- Run voice chat (Discord, Mumble).
Result: games that conflict with EDR use a CONTROLLED override for that process
only. EDR never fully disabled globally.

### Office workflow
- Edit documents (LibreOffice).
- Print.
- Use email (Thunderbird).
- Browse (Firefox).
Result: must pass with default HARDENED profile.

### Video workflow
- Edit video (Kdenlive, DaVinci Resolve via compat).
- Export.
- Play media (VLC, mpv).
Result: must pass with default HARDENED profile.

### Browsing workflow
- Browse, download, use extensions.
Result: must pass with default HARDENED profile. Extensions that need special
permissions use App Permissions consent.

## Pass criteria

A workflow passes if the user completes the task without disabling security
globally. A CONTROLLED override for a specific app/process/time is allowed and
is counted as pass (it is the intended path).

A workflow fails if the only way to complete it is a BREAK-GLASS override or
disabling security entirely. Such a failure blocks the release.

## Evidence

Attach the test run output to the release. Format: one line per workflow,
PASS or FAIL, with the override used (if any).
}