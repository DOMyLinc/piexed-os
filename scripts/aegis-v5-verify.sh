#!/bin/sh
# AEGIS-OS v5 — deliverable + config verification (runs anywhere).
# Checks: docs present, configs present, JSON valid, shell scripts parse,
# behavioral engine rules replay (when built), profile setup configs complete.
# Usage: sh scripts/aegis-v5-verify.sh

set -u
ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
cd "$ROOT" || exit 1
FAIL=0
pass() { printf 'PASS  %s\n' "$1"; }
fail() { printf 'FAIL  %s\n' "$1"; FAIL=1; }

echo "=== AEGIS-OS v5 verification ==="

echo "--- Required v5 docs ---"
for d in MULTIPLATFORM COMPAT_MATRIX LINUXULATOR MDM CLOUDFLARE TEAM BEHAVIORAL_ENGINE INTEGRATION BUILD TEST_MATRIX LIMITS SECURITY_TOOLS CLOUD INSTALLER; do
  if [ -f "docs/$d.md" ]; then pass "docs/$d.md"; else fail "docs/$d.md missing"; fi
done

echo "--- Compatibility honesty ---"
for term in "Docker" "Flatpak" "Snap" "Android" "iOS" "AppImage" "Nix" "Linuxulator"; do
  if grep -q "$term" docs/COMPAT_MATRIX.md; then pass "COMPAT_MATRIX mentions $term"; else fail "COMPAT_MATRIX missing $term"; fi
done

echo "--- Profiles ---"
for p in pi desktop server enterprise; do
  if [ -f "config/pf/pf.conf.$p" ] && [ -f "config/aegis-packages-$p.txt" ]; then
    pass "profile $p configs"
  else
    fail "profile $p configs missing"
  fi
  if sh scripts/aegis-profile-setup.sh --check "$p" >/dev/null 2>&1; then
    pass "profile $p setup check"
  else
    fail "profile $p setup check"
  fi
done

echo "--- Config formats ---"
for j in config/keycloak/aegis-realm.json config/osquery/osquery.conf config/mdm/android-enterprise.json; do
  if python3 -c "import json,sys; json.load(open('$j'))" 2>/dev/null; then pass "$j valid JSON"; else fail "$j invalid JSON"; fi
done
for x in config/wazuh/aegis_rules.xml; do
  if python3 -c "import xml.dom.minidom,sys; xml.dom.minidom.parse('$x')" 2>/dev/null; then pass "$x valid XML"; else fail "$x invalid XML"; fi
done

echo "--- Shell syntax ---"
for s in scripts/aegis-profile-setup.sh scripts/build-profile.sh scripts/build-freebsd.sh scripts/cloudflare-setup.sh scripts/mdm-enroll.sh scripts/tenant-create.sh scripts/audit-export.sh scripts/geoip-update.sh scripts/gen-sbom.sh scripts/aegis-v5-verify.sh scripts/cloud-check.sh scripts/cloud-bootstrap.sh scripts/cloud-bundle.sh installer/aegis-installer.sh installer/install.sh installer/piexed-installer.sh; do
  if sh -n "$s" 2>/dev/null; then pass "$s syntax"; else fail "$s syntax"; fi
done

echo "--- Tool stack wiring (deliverable 11) ---"
check_file() { if [ -f "$1" ]; then pass "$2"; else fail "$2 ($1 missing)"; fi; }
check_file config/pf/pf.conf.server "pf rulesets"
check_file config/jails/jail.conf "jail templates"
check_file config/wazuh/agent.conf "Wazuh agent config"
check_file config/wazuh/manager.conf "Wazuh manager config"
check_file config/crowdsec/pf_bouncer.yaml "CrowdSec bouncer config"
check_file config/suricata/aegis.rules "Suricata rules"
check_file config/cloudflare/cloudflared/config.yml "Cloudflare Tunnel config"
check_file config/cloudflare/jail.conf "Cloudflare Tunnel jail"
check_file deploy/ansible/site.yml "Ansible site playbook"
check_file deploy/terraform/terraform-provider-aegis/main.go "Terraform provider skeleton"
check_file config/mdm/aegis-mdm.mobileconfig.template "MDM enrollment profile"
check_file config/mdm/android-enterprise.json "Android Enterprise policy"
check_file src/aegis-behavior/src/lib.rs "Rust behavioral engine"
check_file tests/behavior-events.log "behavioral engine test feed"
check_file docs/CLOUD.md "cloud support and Docker limits"
check_file deploy/cloud/aws/terraform/main.tf "AWS Terraform module"
check_file deploy/cloud/aws/terraform/cloud-init.yaml.tftpl "AWS cloud-init"
check_file scripts/cloud-bootstrap.sh "cloud bootstrap"
check_file scripts/cloud-bundle.sh "cloud bundle builder"
check_file installer/aegis-installer.sh "bsdinstall installer"
check_file installer/answers/desktop.env "desktop answer file"
check_file installer/answers/server.env "server answer file"
check_file installer/answers/cloud.env "cloud answer file"
check_file installer/ui/index.html "setup assistant UI"
check_file branding/boot/local.lua "loader animation"
check_file branding/boot/loader.conf.aegis "loader drop-in"
check_file branding/boot/welcome.html "boot animation reference"
check_file docs/INSTALLER.md "installer documentation"

echo "--- Installer and boot assets ---"
if grep -q "Piexed AEGIS OS" branding/boot/welcome.html && grep -q "v9.1.0" branding/boot/welcome.html; then
  pass "boot animation brand and version"
else
  fail "boot animation brand or version"
fi
if grep -q "bsdinstall script" installer/aegis-installer.sh; then
  pass "installer uses bsdinstall script"
else
  fail "installer does not use bsdinstall script"
fi
if python3 scripts/check-installer-ui.py >/tmp/aegis-installer-ui.out 2>&1; then
  pass "installer UI check"
else
  fail "installer UI check"; cat /tmp/aegis-installer-ui.out
fi

echo "--- Ansible roles ---"
for r in aegis_base aegis_deploy aegis_harden aegis_update aegis_audit; do
  if [ -f "deploy/ansible/roles/$r/tasks/main.yml" ]; then pass "role $r"; else fail "role $r missing"; fi
done

echo "--- Behavioral engine replay ---"
if [ -x src/aegis-behavior/target/release/aegis-behavior ]; then
  if src/aegis-behavior/target/release/aegis-behavior replay tests/behavior-events.log >/tmp/aegis-behavior.out 2>&1; then
    fail "behavioral replay reported no alerts"
  else
    rc=$?
    if [ "$rc" -eq 2 ] && grep -q "alerts=6" /tmp/aegis-behavior.out; then
      pass "behavioral replay (6 alerts expected)"
    else
      fail "behavioral replay unexpected (rc=$rc)"; cat /tmp/aegis-behavior.out
    fi
  fi
elif [ -x src/aegis-behavior/target/debug/aegis-behavior ]; then
  if src/aegis-behavior/target/debug/aegis-behavior replay tests/behavior-events.log >/tmp/aegis-behavior.out 2>&1; then
    fail "behavioral replay reported no alerts"
  else
    rc=$?
    if [ "$rc" -eq 2 ] && grep -q "alerts=6" /tmp/aegis-behavior.out; then
      pass "behavioral replay (6 alerts expected)"
    else
      fail "behavioral replay unexpected (rc=$rc)"; cat /tmp/aegis-behavior.out
    fi
  fi
else
  echo "INFO  aegis-behavior not built; run 'cd src/aegis-behavior && cargo test'"
fi

echo "--- Honest limits ---"
for term in "hardware backdoor" "supply-chain" "cold-boot" "DMA"; do
  if grep -qi "$term" docs/LIMITS.md; then pass "LIMITS covers $term"; else fail "LIMITS missing $term"; fi
done

echo "--- Cloud invariants ---"
if sh scripts/cloud-check.sh >/tmp/aegis-cloud-check.out 2>&1; then
  pass "cloud-check"
else
  fail "cloud-check"; cat /tmp/aegis-cloud-check.out
fi

for f in config/aegis-packages-pi.txt config/aegis-packages-desktop.txt config/aegis-packages-server.txt config/aegis-packages-enterprise.txt; do
  if grep -qE '^[[:space:]]*(docker|podman)([[:space:]]|$)' "$f"; then
    fail "$f installs native docker/podman"
  else
    pass "$f has no native docker/podman"
  fi
done

echo "=== Result: $([ $FAIL -eq 0 ] && echo PASS || echo FAIL) ==="
exit $FAIL
