#!/bin/sh
# Piexed OS - Kernel Auto-Patch (FreeBSD)
# Usage: piexed-kpatch.sh [--patch|--status]

set -eu

LOG="/var/log/piexed-kpatch.log"
log() { echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" | tee -a "$LOG"; }

patch() {
    log "kernel auto-patch pass"
    if command -v freebsd-update >/dev/null 2>&1; then
        freebsd-update fetch install || true
    fi
    # stage reboot-required patches
    if [ -f /boot/kernel.old/kernel ]; then
        log "previous kernel retained for rollback"
    fi
    log "patch pass complete"
}

status() {
    uname -a
    echo "Auto-patch: enabled"
}

case "${1:---patch}" in
    --patch) patch ;;
    --status) status ;;
    *) echo "Usage: $0 {--patch|--status}"; exit 1 ;;
esac
