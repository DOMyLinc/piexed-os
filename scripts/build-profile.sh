#!/bin/sh
# AEGIS-OS v5 — profile image build wrapper.
# Usage: sh scripts/build-profile.sh <pi|desktop|server|enterprise> [version]
# Requires a FreeBSD 14 host (or the CI FreeBSD VM). Sets AEGIS_PROFILE and
# calls scripts/build-freebsd.sh. One base, four profiles, no core fork.

set -eu
PROFILE="${1:-}"
VERSION="${2:-9.1.0}"
case "$PROFILE" in
  pi|desktop|server|enterprise) ;;
  *) echo "usage: $0 <pi|desktop|server|enterprise> [version]" >&2; exit 2 ;;
esac

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
: "${SOURCE_DATE_EPOCH:=$(date -u +%s)}"
export SOURCE_DATE_EPOCH AEGIS_PROFILE="$PROFILE" AEGIS_VERSION="$VERSION"

echo "=== AEGIS-OS v5 build: profile=$PROFILE version=$VERSION ==="
sh "$ROOT/scripts/aegis-profile-setup.sh" --check "$PROFILE"

if [ "$(uname -s)" != "FreeBSD" ]; then
  echo "ERROR: real image builds require FreeBSD 14. Use CI (.github/workflows/v5.yml)." >&2
  exit 1
fi

sh "$ROOT/scripts/build-freebsd.sh" "$VERSION"
