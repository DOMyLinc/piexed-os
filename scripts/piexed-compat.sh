#!/bin/sh
# Piexed OS - Compatibility layer
# Run Windows, Android and macOS apps on Piexed OS (FreeBSD base).

set -eu

LOG="/var/log/piexed-compat.log"
log() { echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" | tee -a "$LOG"; }

install_wine() {
    log "installing Wine (Windows apps)"
    pkg install -y wine winetricks 2>/dev/null || true
}

install_android() {
    log "installing Android compat (Linuxulator + Waydroid)"
    # FreeBSD Linuxulator
    kldload linux 2>/dev/null || true
    kldload linux64 2>/dev/null || true
    pkg install -y waydroid 2>/dev/null || true
}

install_mac() {
    log "installing macOS compat (Darling)"
    # Darling requires Linux compat; best-effort
    pkg install -y darling 2>/dev/null || log "Darling not available in ports yet"
}

run_windows() {
    # usage: piexed-compat.sh run-windows app.exe
    exec wine "$@"
}

run_android() {
    exec waydroid session start 2>/dev/null || true
    exec waydroid app launch "$@" 2>/dev/null || true
}

case "${1:-}" in
    install-windows) install_wine ;;
    install-android) install_android ;;
    install-mac) install_mac ;;
    install-all) install_wine; install_android; install_mac ;;
    run-windows) shift; run_windows "$@" ;;
    run-android) shift; run_android "$@" ;;
    status)
        echo "Windows (Wine): $(command -v wine >/dev/null && echo installed || echo missing)"
        echo "Android (Waydroid): $(command -v waydroid >/dev/null && echo installed || echo missing)"
        echo "macOS (Darling): $(command -v darling >/dev/null && echo installed || echo missing)"
        ;;
    *)
        echo "Usage: $0 {install-all|install-windows|install-android|install-mac|run-windows <exe>|run-android <apk>|status}"
        exit 1
        ;;
esac
