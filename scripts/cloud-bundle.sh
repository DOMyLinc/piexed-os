#!/bin/sh
# AEGIS-OS — make a cloud release bundle on a FreeBSD build host.
# The bundle contains profile configs, the profile setup script, the Cloudflare
# setup script, the cloud bootstrap script and the four release binaries. It
# contains no secrets.
#
# Usage: sh scripts/cloud-bundle.sh <profile> [version] [output-dir]

set -eu

PROFILE="${1:-}"
VERSION="${2:-9.1.0}"
OUT="${3:-output}"

case "$PROFILE" in
  pi|desktop|server|enterprise) ;;
  *) echo "usage: $0 <pi|desktop|server|enterprise> [version] [output-dir]" >&2; exit 2 ;;
esac

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
cd "$ROOT" || exit 1

if [ "$(uname -s)" != "FreeBSD" ]; then
  echo "ERROR: cloud bundles must be built on FreeBSD." >&2
  echo "A Linux build contains Linux binaries and is not valid for a FreeBSD AMI." >&2
  exit 1
fi

for b in aegis-core aegis-behavior aegis-crypt piexed-fw; do
  if [ ! -x "src/$b/target/release/$b" ]; then
    echo "ERROR: missing src/$b/target/release/$b" >&2
    echo "Run 'make build-rust' on this FreeBSD host first." >&2
    exit 1
  fi
done

NAME="aegis-cloud-$PROFILE-$VERSION"
STAGE="$OUT/$NAME"
ARCHIVE="$OUT/$NAME.tar.gz"

rm -rf "$STAGE"
mkdir -p "$STAGE/bin" "$STAGE/scripts" "$OUT"

# Configuration is the shipped, reviewed profile configuration.
cp -R "$ROOT/config/." "$STAGE/config/"
cp "$ROOT/scripts/aegis-profile-setup.sh" "$STAGE/scripts/aegis-profile-setup.sh"
cp "$ROOT/scripts/cloud-bootstrap.sh" "$STAGE/scripts/cloud-bootstrap.sh"
cp "$ROOT/scripts/cloudflare-setup.sh" "$STAGE/scripts/cloudflare-setup.sh"
chmod 0755 "$STAGE/scripts/aegis-profile-setup.sh" "$STAGE/scripts/cloud-bootstrap.sh" \
  "$STAGE/scripts/cloudflare-setup.sh"

for b in aegis-core aegis-behavior aegis-crypt piexed-fw; do
  cp "src/$b/target/release/$b" "$STAGE/bin/$b"
  chmod 0755 "$STAGE/bin/$b"
done

printf 'bundle=%s\nprofile=%s\nversion=%s\nbuilt_at=%s\n' \
  "$NAME" "$PROFILE" "$VERSION" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
  > "$STAGE/manifest.txt"

# Deterministic archive metadata where bsdtar supports it. Order is stable.
tar -czf "$ARCHIVE" -C "$OUT" \
  --uid 0 --gid 0 --uname root --gname wheel \
  "$NAME"
SUM="$(sha256 -q "$ARCHIVE")"
printf '%s  %s\n' "$SUM" "$(basename "$ARCHIVE")" > "$ARCHIVE.sha256"
rm -rf "$STAGE"

echo "bundle:  $ARCHIVE"
echo "sha256:  $SUM"
echo "publish both files over HTTPS, then set:"
echo "  TF_VAR_aegis_bundle_url=https://.../$(basename "$ARCHIVE")"
echo "  TF_VAR_aegis_bundle_sha256=$SUM"
