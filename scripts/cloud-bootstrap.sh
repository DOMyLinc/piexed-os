#!/bin/sh
# AEGIS-OS — apply a signed cloud bundle on a FreeBSD instance.
# The bundle is extracted first; this script installs the binaries, applies the
# profile, hardens sshd and records cloud metadata. It does not fetch secrets.
#
# Usage (root, after bundle extraction):
#   AEGIS_CLOUD_PROVIDER=aws AEGIS_CLOUD_REGION=us-east-1 \
#   AEGIS_BUNDLE_SHA256=<hex> sh scripts/cloud-bootstrap.sh server

set -eu

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
PROFILE="${1:-}"
case "$PROFILE" in
  pi|desktop|server|enterprise) ;;
  *) echo "usage: $0 <pi|desktop|server|enterprise>" >&2; exit 2 ;;
esac

if [ "$(uname -s)" != "FreeBSD" ]; then
  echo "ERROR: cloud-bootstrap requires FreeBSD (this is $(uname -s))" >&2
  exit 1
fi
if [ "$(id -u)" -ne 0 ]; then
  echo "ERROR: cloud-bootstrap requires root" >&2
  exit 1
fi

for b in aegis-core aegis-behavior aegis-crypt piexed-fw; do
  if [ ! -f "$ROOT/bin/$b" ]; then
    echo "ERROR: bundle is missing bin/$b" >&2
    exit 1
  fi
done
if [ ! -f "$ROOT/scripts/aegis-profile-setup.sh" ]; then
  echo "ERROR: bundle is missing scripts/aegis-profile-setup.sh" >&2
  exit 1
fi

echo "=== AEGIS cloud bootstrap: $PROFILE ==="

# Install only the four reviewed binaries. Do not install any file from the
# bundle as setuid.
install -d -m 0755 /usr/local/bin /etc/aegis /var/db/aegis
for b in aegis-core aegis-behavior aegis-crypt piexed-fw; do
  install -m 0755 "$ROOT/bin/$b" "/usr/local/bin/$b"
done

# Apply the same profile setup as an installed image. No separate cloud path.
sh "$ROOT/scripts/aegis-profile-setup.sh" "$PROFILE"

# Management access: key-only SSH, no root login. If sshd is not installed,
# skip it; the server profile uses it, the Pi profile may not.
SSHD=/etc/ssh/sshd_config
if [ -f "$SSHD" ]; then
  sysrc sshd_enable=YES >/dev/null 2>&1 || true
  if grep -q '^[#[:space:]]*PasswordAuthentication' "$SSHD"; then
    sed -i '' 's/^[#[:space:]]*PasswordAuthentication.*/PasswordAuthentication no/' "$SSHD"
  else
    printf '\nPasswordAuthentication no\n' >> "$SSHD"
  fi
  if grep -q '^[#[:space:]]*PermitRootLogin' "$SSHD"; then
    sed -i '' 's/^[#[:space:]]*PermitRootLogin.*/PermitRootLogin no/' "$SSHD"
  else
    printf 'PermitRootLogin no\n' >> "$SSHD"
  fi
  service sshd restart >/dev/null 2>&1 || true
fi

# Record what the instance is. This is not a secret store.
META_URL="http://169.254.169.254/latest/meta-data"
meta() {
  fetch -q -o - "$META_URL/$1" 2>/dev/null || true
}
INSTANCE_ID="$(meta instance-id)"
AZ="$(meta placement/availability-zone)"
REGION="${AZ%?}"
{
  printf 'profile=%s\n' "$PROFILE"
  printf 'provider=%s\n' "${AEGIS_CLOUD_PROVIDER:-unknown}"
  printf 'region=%s\n' "${AEGIS_CLOUD_REGION:-$REGION}"
  printf 'instance_id=%s\n' "$INSTANCE_ID"
  printf 'bundle_sha256=%s\n' "${AEGIS_BUNDLE_SHA256:-unknown}"
  printf 'applied_at=%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
} > /etc/aegis/cloud.conf
chmod 0600 /etc/aegis/cloud.conf

# Fail loudly if the network policy did not load. A cloud host with no pf is
# not an AEGIS host.
if ! pfctl -s info >/dev/null 2>&1; then
  echo "ERROR: pf is not active after profile setup" >&2
  exit 1
fi

echo "=== AEGIS cloud bootstrap complete: $PROFILE ==="
echo "evidence: cat /etc/aegis/cloud.conf; pfctl -s info; jls"
