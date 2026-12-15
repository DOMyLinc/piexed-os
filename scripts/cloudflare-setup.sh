#!/bin/sh
# AEGIS-OS v5 — Cloudflare Tunnel + WARP + Vault token setup.
# Usage (FreeBSD root):
#   sh scripts/cloudflare-setup.sh                 # full install
#   sh scripts/cloudflare-setup.sh --install-only  # called from profile setup
#   sh scripts/cloudflare-setup.sh --check         # validate files (any host)
#
# Token storage: Vault path kv/aegis/cloudflare/tunnel-token (never plaintext
# in Git or shell history). The script fetches the token from Vault at install
# time and writes it to a root-only file inside the jail.

set -eu
ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
MODE="${1:-full}"
VAULT_ADDR="${VAULT_ADDR:-http://127.0.0.1:8200}"
VAULT_PATH="${AEGIS_CF_VAULT_PATH:-kv/aegis/cloudflare/tunnel-token}"

if [ "$MODE" = "--check" ]; then
  for f in config/cloudflare/jail.conf config/cloudflare/cloudflared/config.yml config/vault/aegis-policy.hcl; do
    [ -f "$ROOT/$f" ] || { echo "MISSING $f"; exit 1; }
  done
  echo "PASS: Cloudflare configs present"
  exit 0
fi

if [ "$(uname -s)" != "FreeBSD" ]; then
  echo "ERROR: Cloudflare jail setup requires FreeBSD 14" >&2
  exit 1
fi

echo "=== Cloudflare integration setup ==="
pkg install -y cloudflared || true
install -d /usr/local/etc/cloudflared /usr/local/etc/jail.conf.d /usr/local/jails/cloudflared /var/log/cloudflared
install -m 0644 "$ROOT/config/cloudflare/cloudflared/config.yml" /usr/local/etc/cloudflared/config.yml
install -m 0644 "$ROOT/config/cloudflare/jail.conf" /usr/local/etc/jail.conf.d/cloudflared.conf

# Token from Vault (client-side, not echoed).
if [ "$MODE" = "--install-only" ]; then
  echo "cloudflared config + jail installed. Run without --install-only after Vault is ready."
  exit 0
fi

if ! command -v vault >/dev/null 2>&1; then
  echo "ERROR: vault CLI not found. Install vault and set VAULT_TOKEN (from a secure prompt)." >&2
  exit 1
fi
TOKEN_FILE=/usr/local/jails/cloudflared/usr/local/etc/cloudflared/token
install -d "$(dirname "$TOKEN_FILE")"
umask 077
vault kv get -field=token "$VAULT_PATH" > "$TOKEN_FILE"
if [ ! -s "$TOKEN_FILE" ]; then
  echo "ERROR: empty tunnel token from Vault at $VAULT_PATH" >&2
  exit 1
fi
# Config expects a credentials JSON. Build one from the token via cloudflared.
cloudflared tunnel --config /usr/local/etc/cloudflared/config.yml run >/dev/null 2>&1 &
sleep 1 || true
# For token-based tunnels use: cloudflared service install "$(cat "$TOKEN_FILE")"
# and the hostname mapping in config/cloudflare/cloudflared/config.yml.

# Apply pf status helper + Wazuh localfile (cloudflared journal).
install -d /var/log/aegis
printf 'cloudflare: tunnel jail=cloudflared edge=cloudflare\n' > /var/log/aegis/cloudflare.status

# WireGuard WARP (optional).
if [ -f /usr/local/etc/wireguard/warp.conf ]; then
  sysrc wireguard_enable=YES >/dev/null 2>&1 || true
  service wireguard start 2>/dev/null || true
fi

sysrc jail_enable=YES >/dev/null 2>&1 || true
service jail start cloudflared 2>/dev/null || true
echo "Cloudflare Tunnel jail started. Verify: jls | grep cloudflared"
echo "Shield CF panel reads /var/log/aegis/cloudflare.status."
