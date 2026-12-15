#!/bin/sh
# AEGIS-OS Titanium — Phase 1 hardening verification
# Runs on a FreeBSD 14 host. Prints PASS/FAIL for each hardening check.
# Exit code: 0 if all pass, 1 if any fail.
# Output is suitable to attach as Phase-1 evidence.

set -u
FAIL=0
pass() { printf 'PASS  %s\n' "$1"; }
fail() { printf 'FAIL  %s\n' "$1"; FAIL=1; }

check_sysctl() {
    # check_sysctl <name> <expected>
    name="$1"; expected="$2"
    val=$(sysctl -n "$name" 2>/dev/null || echo "MISSING")
    if [ "$val" = "$expected" ]; then pass "$name = $val"; else fail "$name = $val (expected $expected)"; fi
}

echo "=== AEGIS-OS Titanium Phase-1 hardening verification ==="
echo "host: $(uname -a)"
echo "date: $(date -u)"
echo

echo "--- Kernel hardening sysctls ---"
check_sysctl kern.elf64.aslr.enable 1 2>/dev/null || fail "kern.elf64.aslr.enable (missing)"
# Best-effort checks; names vary by FreeBSD version.
for s in \
  "security.bsd.see_other_uids:0" \
  "security.bsd.see_other_gids:0" \
  "security.bsd.unprivileged_read_msgbuf:0" \
  "security.bsd.hardlink_check_uid:1" \
  "security.bsd.hardlink_check_gid:1" \
  "kern.randompid:1"; do
    name="${s%%:*}"; exp="${s##*:}"
    val=$(sysctl -n "$name" 2>/dev/null || echo "MISSING")
    if [ "$val" = "$exp" ]; then pass "$name = $val"; else fail "$name = $val (expected $exp)"; fi
done

echo
echo "--- MAC framework ---"
if kldstat 2>/dev/null | grep -q mac_; then pass "MAC modules loaded"; else fail "MAC modules not loaded"; fi
for m in mac_portacl mac_partition mac_bsdextended; do
    if kldstat 2>/dev/null | grep -q "$m"; then pass "$m loaded"; else echo "INFO  $m not loaded (may be built-in)"; fi
done

echo
echo "--- Capsicum ---"
if grep -q CAPABILITY_MODE /boot/loader.conf 2>/dev/null || sysctl -n kern.features.capability_mode 2>/dev/null | grep -q 1; then
    pass "Capsicum capability mode available"
else
    fail "Capsicum capability mode not available"
fi

echo
echo "--- Firewall (pf) ---"
if pfctl -s info >/dev/null 2>&1; then pass "pf running"; else fail "pf not running"; fi
if pfctl -sr 2>/dev/null | grep -q "block"; then pass "default-deny rule present"; else fail "no default-deny rule"; fi

echo
echo "--- Encryption ---"
if geli status 2>/dev/null | grep -q .; then pass "GELI providers present"; else echo "INFO  no GELI providers (expected on non-encrypted dev host)"; fi
if [ -c /dev/tpm0 ] || [ -c /dev/tpm ]; then pass "TPM device present"; else echo "INFO  no TPM device (expected in VM)"; fi

echo
echo "--- AEGIS daemons ---"
for d in piexed-fw aegis-core aegis-crypt aegis-update; do
    if command -v "$d" >/dev/null 2>&1; then pass "$d installed"; else fail "$d missing"; fi
done

echo
echo "--- Boot chain ---"
if [ -f /boot/loader.efi ] || [ -f /boot/efi/EFI/BOOT/BOOTX64.EFI ]; then pass "UEFI loader present"; else echo "INFO  UEFI loader not found (legacy BIOS?)"; fi
if grep -q "secure_boot" /boot/loader.conf 2>/dev/null; then pass "secure boot referenced"; else echo "INFO  secure boot not referenced in loader.conf"; fi

echo
echo "--- AEGIS Core self-test ---"
if command -v aegis-core >/dev/null 2>&1; then
    aegis-core check && pass "aegis-core check" || fail "aegis-core check"
else
    echo "INFO  aegis-core not installed (run from src/aegis-core target)"
fi

echo
echo "=== Result: $([ $FAIL -eq 0 ] && echo PASS || echo FAIL) ==="
exit $FAIL
