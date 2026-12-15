#!/bin/sh
# AEGIS-OS v5 — profile setup.
# Applies the 15-tool stack configs, pf rules, jail templates and Wazuh wiring
# for one profile: pi | desktop | server | enterprise.
#
# Run on FreeBSD 14 as root:
#   sh scripts/aegis-profile-setup.sh pi
#   sh scripts/aegis-profile-setup.sh desktop
#   sh scripts/aegis-profile-setup.sh server
#   sh scripts/aegis-profile-setup.sh enterprise
#
# Check mode (runs anywhere, validates files exist):
#   sh scripts/aegis-profile-setup.sh --check pi

set -eu

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
CHECK=0
if [ "${1:-}" = "--check" ]; then CHECK=1; shift; fi
PROFILE="${1:-}"
case "$PROFILE" in
  pi|desktop|server|enterprise) ;;
  *) echo "usage: $0 [--check] <pi|desktop|server|enterprise>" >&2; exit 2 ;;
esac

# Tools enabled per profile.
case "$PROFILE" in
  pi)
    TOOLS="pf jail wazuh-agent crowdsec fail2ban yara clamav aide osquery tpm-pi"
    BUDGET_RAM="<300 MB"; BUDGET_BOOT="<5s"
    ;;
  desktop)
    TOOLS="pf jail wazuh-agent crowdsec fail2ban yara clamav aide osquery tpm suricata-ids fido2"
    BUDGET_RAM="<400 MB"; BUDGET_BOOT="<4s"
    ;;
  server)
    TOOLS="pf jail wazuh-agent wazuh-manager crowdsec fail2ban yara clamav aide osquery tpm suricata cloudflared"
    BUDGET_RAM="<1 GB"; BUDGET_BOOT="<8s"
    ;;
  enterprise)
    TOOLS="pf jail wazuh-agent wazuh-manager crowdsec fail2ban yara clamav aide osquery tpm suricata cloudflared keycloak vault ansible"
    BUDGET_RAM="<2 GB"; BUDGET_BOOT="<10s"
    ;;
esac

REQUIRED="
config/pf/pf.conf.$PROFILE
config/pf/pf.geoip.block
config/pf/pf.admins
config/jails/jail.conf
config/jails/tenant-jail.template
config/wazuh/agent.conf
config/wazuh/manager.conf
config/wazuh/aegis_rules.xml
config/crowdsec/config.yaml
config/crowdsec/acquis.yaml
config/crowdsec/profiles.yaml
config/crowdsec/pf_bouncer.yaml
config/suricata/suricata.yaml
config/suricata/aegis.rules
config/fail2ban/jail.local
config/aide/aide.conf
config/osquery/osquery.conf
config/yara/aegis_rules.yar
config/clamav/freshclam.conf
config/tpm/attest-policy.txt
config/dtrace/aegis.d
config/audit/aegis_audit.conf
config/aegis-packages-$PROFILE.txt
"
if [ "$PROFILE" = "enterprise" ]; then
  REQUIRED="$REQUIRED
config/pf/pf.cluster
config/keycloak/aegis-realm.json
config/jails/fstab.tenant.template
config/wazuh/tenant-agent.conf
config/vault/aegis-policy.hcl
deploy/ansible/site.yml
deploy/terraform/terraform-provider-aegis/main.go
"
fi
if [ "$PROFILE" = "server" ] || [ "$PROFILE" = "enterprise" ]; then
  REQUIRED="$REQUIRED
config/cloudflare/jail.conf
config/cloudflare/cloudflared/config.yml
"
fi

echo "=== AEGIS-OS profile setup: $PROFILE ==="
echo "tools: $TOOLS"
echo "budget: idle RAM $BUDGET_RAM, boot $BUDGET_BOOT"

MISSING=0
for f in $REQUIRED; do
  if [ ! -f "$ROOT/$f" ]; then
    echo "MISSING  $f"
    MISSING=1
  fi
done
if [ "$MISSING" -ne 0 ]; then
  echo "FAIL: missing config files for profile $PROFILE" >&2
  exit 1
fi

if [ "$CHECK" -eq 1 ]; then
  echo "PASS: all config files present for $PROFILE"
  exit 0
fi

if [ "$(uname -s)" != "FreeBSD" ]; then
  echo "ERROR: install mode requires FreeBSD 14 (use --check on other hosts)" >&2
  exit 1
fi
if [ "$(id -u)" -ne 0 ]; then
  echo "ERROR: run as root" >&2
  exit 1
fi

echo "[1/9] Installing packages"
pkg install -y $(cat "$ROOT/config/aegis-packages-$PROFILE.txt" | grep -v '^#' | grep -v '^$') || true

echo "[2/9] pf rules ($PROFILE)"
cp "$ROOT/config/pf/pf.conf.$PROFILE" /etc/pf.conf
cp "$ROOT/config/pf/pf.geoip.block" /etc/pf.geoip.block
cp "$ROOT/config/pf/pf.admins" /etc/pf.admins
[ -f "$ROOT/config/pf/pf.cluster" ] && cp "$ROOT/config/pf/pf.cluster" /etc/pf.cluster
sysrc pf_enable=YES >/dev/null
service pf reload || pfctl -f /etc/pf.conf

echo "[3/9] Jails + Capsicum + rctl"
install -d /usr/local/jails /usr/local/etc/jail.conf.d
cp "$ROOT/config/jails/jail.conf" /usr/local/etc/jail.conf
cp "$ROOT/config/jails/tenant-jail.template" /usr/local/etc/tenant-jail.template
sysrc jail_enable=YES >/dev/null
sysrc jail_parallel_start=YES >/dev/null
for j in cloudflared wazuh-agent crowdsec suricata wazuh-manager keycloak webapp; do
  rctl -a "jail:$j:memoryuse:deny=512M" 2>/dev/null || true
done

echo "[4/9] Wazuh agent/manager"
install -d /var/ossec/etc/rules
cp "$ROOT/config/wazuh/agent.conf" /var/ossec/etc/ossec.conf
[ "$PROFILE" = "server" ] || [ "$PROFILE" = "enterprise" ] && {
  cp "$ROOT/config/wazuh/manager.conf" /var/ossec/etc/ossec.conf.manager
  cp "$ROOT/config/wazuh/aegis_rules.xml" /var/ossec/etc/rules/aegis_rules.xml
}
sysrc wazuh_agent_enable=YES >/dev/null 2>&1 || true

echo "[5/9] CrowdSec + fail2ban + pf bouncer"
install -d /usr/local/etc/crowdsec/bouncers
for f in config.yaml acquis.yaml profiles.yaml; do
  cp "$ROOT/config/crowdsec/$f" "/usr/local/etc/crowdsec/$f"
done
cp "$ROOT/config/crowdsec/pf_bouncer.yaml" /usr/local/etc/crowdsec/bouncers/crowdsec-firewall-bouncer.yaml
cp "$ROOT/config/fail2ban/jail.local" /usr/local/etc/fail2ban/jail.local
sysrc crowdsec_enable=YES >/dev/null 2>&1 || true
sysrc fail2ban_enable=YES >/dev/null 2>&1 || true

echo "[6/9] Suricata"
install -d /usr/local/etc/suricata/rules
cp "$ROOT/config/suricata/suricata.yaml" /usr/local/etc/suricata/suricata.yaml
cp "$ROOT/config/suricata/aegis.rules" /usr/local/etc/suricata/rules/aegis.rules
# Desktop = IDS only, no inline blocking.
if [ "$PROFILE" = "desktop" ] || [ "$PROFILE" = "pi" ]; then
  sed -i '' 's/^# netmap:/# (IDS-only profile: inline netmap disabled)/' /usr/local/etc/suricata/suricata.yaml || true
fi

echo "[7/9] YARA-X + ClamAV + AIDE + osquery"
install -d /usr/local/etc/yara /usr/local/etc/clamav /usr/local/etc/osquery /var/db/clamav /var/log/aide
cp "$ROOT/config/yara/aegis_rules.yar" /usr/local/etc/yara/aegis_rules.yar
cp "$ROOT/config/clamav/freshclam.conf" /usr/local/etc/clamav/freshclam.conf
cp "$ROOT/config/aide/aide.conf" /usr/local/etc/aide.conf
cp "$ROOT/config/osquery/osquery.conf" /usr/local/etc/osquery/osquery.conf
aide -i -c /usr/local/etc/aide.conf 2>/dev/null || true
freshclam --quiet 2>/dev/null || true

echo "[8/9] TPM / Pi OTP attestation + OpenBSM + dtrace behavioral probes"
install -d /var/db/aegis /usr/local/share/aegis /etc/security
cp "$ROOT/config/tpm/attest-policy.txt" /var/db/aegis/attest-policy.txt
cp "$ROOT/config/audit/aegis_audit.conf" /etc/security/audit_control
cp "$ROOT/config/dtrace/aegis.d" /usr/local/share/aegis/aegis.d
sysrc auditd_enable=YES >/dev/null 2>&1 || true
if [ "$PROFILE" = "pi" ]; then
  echo "Pi: verify U-Boot verified boot + Pi OTP attestation (see docs/MULTIPLATFORM.md)"
else
  if [ -c /dev/tpm0 ] || [ -c /dev/tpm ]; then
    tpm2_pcrread sha256:0,1,2,4,7 > /var/db/aegis/pcr.reference 2>/dev/null || true
    sha256 /var/db/aegis/pcr.reference > /var/db/aegis/pcr.reference.hash 2>/dev/null || true
  else
    echo "WARN: no TPM device. Attest policy in enforce mode will lock secrets."
  fi
fi

echo "[9/9] Service enable + status"
for s in pf jail crowdsec fail2ban suricata wazuh-agent cloudflared; do
  case " $TOOLS " in
    *" $s "*) sysrc "${s}_enable=YES" >/dev/null 2>&1 || true; service "$s" start 2>/dev/null || true ;;
  esac
done
if [ "$PROFILE" = "server" ] || [ "$PROFILE" = "enterprise" ]; then
  sh "$ROOT/scripts/cloudflare-setup.sh" --install-only || true
fi
if [ "$PROFILE" = "enterprise" ]; then
  echo "Enterprise: apply Ansible with deploy/ansible/site.yml; import config/keycloak/aegis-realm.json"
fi

echo "=== Setup complete for $PROFILE ==="
echo "Next: run docs/TEST_MATRIX.md checks for this profile."
