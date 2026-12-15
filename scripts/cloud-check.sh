#!/bin/sh
# AEGIS-OS — cloud config check (runs anywhere; no cloud account needed).
# Checks the AWS module, cloud-init safety properties and honest docs.
# Runtime cloud tests are NOT RUN. This script does not change that.

set -u
ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
cd "$ROOT" || exit 1
FAIL=0
pass() { printf 'PASS  %s\n' "$1"; }
fail() { printf 'FAIL  %s\n' "$1"; FAIL=1; }
need_file() { if [ -f "$1" ]; then pass "$1"; else fail "$1 missing"; fi; }
need_text() {
  if grep -qF -- "$2" "$1" 2>/dev/null; then pass "$1: $3"; else fail "$1: missing $3"; fi
}

echo "=== AEGIS cloud config check ==="
for f in docs/CLOUD.md docs/COMPAT_MATRIX.md docs/LIMITS.md docs/TEST_MATRIX.md \
  deploy/cloud/aws/README.md \
  deploy/cloud/aws/terraform/main.tf \
  deploy/cloud/aws/terraform/variables.tf \
  deploy/cloud/aws/terraform/outputs.tf \
  deploy/cloud/aws/terraform/cloud-init.yaml.tftpl \
  scripts/cloud-bootstrap.sh scripts/cloud-bundle.sh; do
  need_file "$f"
done

echo "--- AWS safety invariants ---"
need_text deploy/cloud/aws/terraform/main.tf 'http_tokens                 = "required"' "IMDSv2 required"
need_text deploy/cloud/aws/terraform/main.tf 'encrypted             = true' "encrypted root"
need_text deploy/cloud/aws/terraform/main.tf 'count = var.admin_cidr == "" ? 0 : 1' "no SSH by default"
need_text deploy/cloud/aws/terraform/main.tf '/aws/service/freebsd/' "SSM AMI lookup"
need_text deploy/cloud/aws/terraform/main.tf 'source_dest_check           = true' "source/dest check"
need_text deploy/cloud/aws/terraform/variables.tf '^https://' "HTTPS bundle URL"
need_text deploy/cloud/aws/terraform/cloud-init.yaml.tftpl 'sha256 -q' "SHA-256 check"
need_text deploy/cloud/aws/terraform/cloud-init.yaml.tftpl 'mismatch' "fail closed"
need_text scripts/cloud-bundle.sh 'must be built on FreeBSD' "FreeBSD-only bundle"
need_text scripts/cloud-bundle.sh 'cloudflare-setup.sh' "Cloudflare setup included in bundle"
need_text scripts/cloud-bootstrap.sh 'pf is not active' "pf required"

echo "--- Honest container position ---"
need_text docs/CLOUD.md 'does **not** run as a Docker container' "no Docker image claim"
need_text docs/CLOUD.md 'Linux bhyve guest' "bhyve Docker path"
need_text docs/CLOUD.md 'AWS ECS, EKS, Fargate, Lambda' "managed service limit"
if grep -qE '^[[:space:]]*(docker|podman)([[:space:]]|$)' config/aegis-packages-*.txt 2>/dev/null; then
  fail "AEGIS profile package list still installs docker/podman"
else
  pass "AEGIS profile package lists have no docker/podman"
fi

echo "--- Unresolved Terraform template variables ---"
if python3 - <<'PY'
from pathlib import Path
import re, sys
p = Path("deploy/cloud/aws/terraform/cloud-init.yaml.tftpl")
s = p.read_text()
known = {"hostname", "profile", "aws_region", "bundle_url", "bundle_sha256"}
found = set(re.findall(r"\$\{([a-z0-9_]+)\}", s))
bad = found - known
if bad:
    print("unknown template vars: " + ", ".join(sorted(bad)))
    sys.exit(1)
for k in known:
    if "${" + k + "}" not in s:
        print("missing template var: " + k)
        sys.exit(1)
sys.exit(0)
PY
then pass "cloud-init template variables"; else fail "cloud-init template variables"; fi

echo "=== Result: $([ $FAIL -eq 0 ] && echo PASS || echo FAIL) ==="
exit $FAIL
