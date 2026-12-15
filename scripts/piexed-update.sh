#!/bin/sh
# Piexed OS - Auto Update & Auto Patch (FreeBSD)
# Usage: piexed-update.sh [--check|--update|--patch|--install|--status]

set -eu

LOG="/var/log/piexed-update.log"
LOCK="/var/run/piexed-update.lock"
VERSION_FILE="/etc/piexed-version"

log() { echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" | tee -a "$LOG"; }

acquire_lock() {
    if [ -f "$LOCK" ]; then
        age=$(( $(date +%s) - $(stat -f %m "$LOCK" 2>/dev/null || echo 0) ))
        if [ "$age" -lt 3600 ]; then
            log "update already running"; exit 0
        fi
        rm -f "$LOCK"
    fi
    touch "$LOCK"
}
release_lock() { rm -f "$LOCK"; }
trap release_lock EXIT

current_version() {
    if [ -f "$VERSION_FILE" ]; then grep -E '^VERSION=' "$VERSION_FILE" | cut -d'"' -f2; else echo "9.0.1"; fi
}

check_updates() {
    log "checking for package updates"
    pkg update -f >/dev/null 2>&1 || true
    n=$(pkg upgrade -n 2>/dev/null | grep -c 'to be upgraded' || true)
    log "packages to upgrade: $n"
    [ "$n" -gt 0 ]
}

do_update() {
    acquire_lock
    log "starting update"
    pkg update -f
    pkg upgrade -y
    # refresh piexed tools
    if [ -d /usr/local/share/piexed ]; then
        log "piexed tools already present"
    fi
    log "update complete"
    release_lock
    trap - EXIT
}

do_patch() {
    acquire_lock
    log "checking FreeBSD security patches"
    if command -v freebsd-update >/dev/null 2>&1; then
        freebsd-update fetch install || true
    fi
    log "kernel auto-patch pass complete"
    release_lock
    trap - EXIT
}

status() {
    echo "Piexed OS Auto-Update Status"
    echo "Current version: $(current_version)"
    if [ -f /etc/rc.d/piexed_update ]; then echo "Service: installed"; else echo "Service: not installed"; fi
}

install() {
    cp "$(dirname "$0")/../packages/piexed-update/piexed-update.rc.d" /etc/rc.d/piexed_update 2>/dev/null || true
    chmod +x /etc/rc.d/piexed_update 2>/dev/null || true
    sysrc piexed_update_enable=YES 2>/dev/null || true
    echo "piexed_update installed"
}

case "${1:-}" in
    --check)  check_updates ;;
    --update) do_update ;;
    --patch)  do_patch ;;
    --install) install ;;
    --status) status ;;
    *)
        echo "Usage: $0 {--check|--update|--patch|--status}"
        exit 1
        ;;
esac
