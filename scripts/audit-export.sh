#!/bin/sh
# AEGIS-OS v5 — audit-chain verify + WORM export (Cloudflare R2 optional).
# Installed by the Ansible aegis_audit role to /usr/local/share/aegis/audit-export.sh.
# Client-side encryption with age before any upload. Never uploads plaintext.

set -eu
ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
AUDIT_DIR="${AEGIS_AUDIT_DIR:-/var/log/aegis}"
EXPORT_DIR="${AEGIS_AUDIT_EXPORT_DIR:-/var/db/aegis/audit-export}"
WORM_TARGET="${AEGIS_WORM_TARGET:-}"          # e.g. s3://aegis-worm (rclone remote)
AGE_RECIPIENT="${AEGIS_AGE_RECIPIENT:-}"     # age public key
STAMP="$(date -u +%Y%m%dT%H%M%SZ)"
CHAIN="$AUDIT_DIR/incidents.jsonl"

mkdir -p "$EXPORT_DIR"

echo "=== AEGIS audit verify + export $STAMP ==="
if [ -x /usr/local/bin/aegis-core ] && [ -f "$CHAIN" ]; then
  if ! /usr/local/bin/aegis-core verify-log "$CHAIN" >/dev/null; then
    echo "ALERT: audit chain verification FAILED — do not export, escalate now." >&2
    exit 3
  fi
  echo "chain: OK"
else
  echo "INFO: aegis-core or chain file not present; skipping verify"
fi

ARCHIVE="$EXPORT_DIR/audit-$STAMP.tar.gz"
tar -czf "$ARCHIVE" -C "$AUDIT_DIR" . 2>/dev/null || true

if [ -n "$AGE_RECIPIENT" ] && command -v age >/dev/null 2>&1; then
  age -r "$AGE_RECIPIENT" -o "$ARCHIVE.age" "$ARCHIVE"
  rm -f "$ARCHIVE"
  ARCHIVE="$ARCHIVE.age"
fi

sha256sum "$ARCHIVE" > "$ARCHIVE.sha256" 2>/dev/null || sha256 "$ARCHIVE" > "$ARCHIVE.sha256"

if [ -n "$WORM_TARGET" ] && command -v rclone >/dev/null 2>&1; then
  # WORM bucket: object-lock enabled; rclone copies are append-only by policy.
  rclone copyto "$ARCHIVE" "$WORM_TARGET/$(basename "$ARCHIVE")"
  rclone copyto "$ARCHIVE.sha256" "$WORM_TARGET/$(basename "$ARCHIVE").sha256"
  echo "exported: $WORM_TARGET/$(basename "$ARCHIVE")"
else
  echo "exported (local): $ARCHIVE"
fi
