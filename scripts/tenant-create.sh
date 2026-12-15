#!/bin/sh
# AEGIS-OS v5 — create an isolated tenant (Enterprise profile).
# Usage (FreeBSD root): sh scripts/tenant-create.sh <tenant> <ipv4 10.77.2.x>
# Creates: ZFS dataset (encrypted), jail from template, audit log, Wazuh agent
# group. No cross-tenant visibility.

set -eu
ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
TENANT="${1:-}"
IP="${2:-}"
if [ -z "$TENANT" ] || [ -z "$IP" ]; then
  echo "usage: $0 <tenant> <ipv4 10.77.2.x>" >&2
  exit 2
fi
case "$TENANT" in
  *[!a-z0-9-]*|"") echo "ERROR: tenant must be lowercase letters, digits, hyphen" >&2; exit 2 ;;
esac
case "$IP" in
  10.77.2.*) ;;
  *) echo "ERROR: tenant IP must be in 10.77.2.0/24" >&2; exit 2 ;;
esac

if [ "$(uname -s)" != "FreeBSD" ]; then
  echo "ERROR: tenant creation requires FreeBSD 14" >&2
  exit 1
fi
if [ "$(id -u)" -ne 0 ]; then
  echo "ERROR: run as root" >&2
  exit 1
fi

echo "=== Creating tenant $TENANT ($IP) ==="
DATASET="zroot/aegis/tenants/$TENANT"
JAIL="/usr/local/jails/$TENANT"

# 1. ZFS dataset (inherit encryption from zroot/aegis/tenants).
if ! zfs list "$DATASET" >/dev/null 2>&1; then
  zfs create -p "$DATASET"
  zfs set quota=50G "$DATASET"
fi
zfs snapshot "$DATASET@initial"

# 2. Jail root from template.
mkdir -p "$JAIL/data" "$JAIL/usr/local/etc"
mount -t nullfs "$(zfs list -H -o mountpoint "$DATASET")" "$JAIL/data" 2>/dev/null || true

# 3. Jail config from template.
sed -e "s/%TENANT%/$TENANT/g" -e "s/%TENANT_IP%/$IP/g" \
  "$ROOT/config/jails/tenant-jail.template" > "/usr/local/etc/jail.conf.d/$TENANT.conf"
printf '/usr/local/jails/%s/data /usr/local/jails/%s/data nullfs rw 0 0\n' "$TENANT" "$TENANT" \
  > "/usr/local/etc/fstab.tenant.$TENANT"

# 4. Per-tenant audit log (hash-chained, WORM export by audit role).
install -d /var/log/aegis/tenants
: > "/var/log/aegis/tenants/$TENANT.jsonl"
chmod 0640 "/var/log/aegis/tenants/$TENANT.jsonl"

# 5. Wazuh agent group config.
if [ -x /var/ossec/bin/agent_groups ]; then
  /var/ossec/bin/agent_groups -a -g "tenant-$TENANT" -q 2>/dev/null || true
  sed "s/%TENANT%/$TENANT/g" "$ROOT/config/wazuh/tenant-agent.conf" \
    > "/var/ossec/etc/shared/tenant-$TENANT/agent.conf" 2>/dev/null || true
fi

# 6. Keycloak group/role (Enterprise). Uses kcadm inside the keycloak jail.
if [ -x /opt/keycloak/bin/kcadm.sh ]; then
  /opt/keycloak/bin/kcadm.sh create groups -r aegis -s name="$TENANT" >/dev/null 2>&1 || true
fi

# 7. Resource caps.
rctl -a "jail:$TENANT:memoryuse:deny=2G" 2>/dev/null || true
rctl -a "jail:$TENANT:pcpu:deny=200" 2>/dev/null || true

# 8. Start jail.
jail -c "$TENANT" 2>/dev/null || true
echo "Tenant $TENANT created: dataset=$DATASET jail=$JAIL audit=/var/log/aegis/tenants/$TENANT.jsonl"
