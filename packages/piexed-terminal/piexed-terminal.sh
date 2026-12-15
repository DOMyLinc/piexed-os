#!/bin/sh
# Piexed Terminal - wraps the system terminal with SSH quick-connect.
# Usage: piexed-terminal [--ssh user@host]

set -eu

TERM_BIN="${PIEXED_TERM:-xfce4-terminal}"
if ! command -v "$TERM_BIN" >/dev/null 2>&1; then
    for c in gnome-terminal konsole xterm urxvt alacritty kitty; do
        if command -v "$c" >/dev/null 2>&1; then TERM_BIN="$c"; break; fi
    done
fi

if [ "${1:-}" = "--ssh" ] && [ -n "${2:-}" ]; then
    exec "$TERM_BIN" -e "ssh ${2}"
fi

if [ -n "${1:-}" ]; then
    exec "$TERM_BIN" -e "$*"
fi

exec "$TERM_BIN"
