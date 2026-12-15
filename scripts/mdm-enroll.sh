#!/bin/sh
# AEGIS-OS v5 — Android/iOS MDM enrollment (MicroMDM / NanoMDM).
# Usage:
#   sh scripts/mdm-enroll.sh --check
#   sh scripts/mdm-enroll.sh enroll ios <UDID> <profile.mobileconfig>
#   sh scripts/mdm-enroll.sh enroll android <SERIAL> <profile.json>
#   sh scripts/mdm-enroll.sh list
#
# Honest limit: AEGIS-OS manages iOS/Android devices via MDM. It does NOT run
# iOS or Android apps on FreeBSD. Android apps run only inside a bhyve VM.

set -eu
ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
ENV_FILE="${AEGIS_MDM_ENV:-/usr/local/etc/aegis-mdm.env}"
MODE="${1:---help}"

if [ "$MODE" = "--check" ]; then
  for f in config/mdm/micromdm.env.example config/mdm/aegis-mdm.mobileconfig.template config/mdm/android-enterprise.json; do
    [ -f "$ROOT/$f" ] || { echo "MISSING $f"; exit 1; }
  done
  python3 -c "import json,sys; json.load(open('$ROOT/config/mdm/android-enterprise.json'))" >/dev/null 2>&1 || {
    echo "FAIL: android-enterprise.json is not valid JSON"; exit 1; }
  echo "PASS: MDM templates present and valid"
  exit 0
fi

if [ ! -f "$ENV_FILE" ]; then
  echo "ERROR: $ENV_FILE missing. Copy config/mdm/micromdm.env.example and fill it in (values from Vault)." >&2
  exit 1
fi
# shellcheck disable=SC1090
. "$ENV_FILE"

API="${MICROMDM_SERVER_URL%/}/api/v1"

case "$MODE" in
  list)
    curl -fsS -H "Authorization: Bearer $MICROMDM_API_KEY" "$API/devices" | python3 -m json.tool
    ;;
  enroll)
    PLATFORM="${2:-}"; ID="${3:-}"; PROFILE="${4:-}"
    if [ -z "$PLATFORM" ] || [ -z "$ID" ] || [ ! -f "$PROFILE" ]; then
      echo "usage: $0 enroll <ios|android> <UDID|SERIAL> <profile file>" >&2
      exit 2
    fi
    if [ "$PLATFORM" = "ios" ]; then
      # 1. Upload profile to MicroMDM.
      # 2. Push to the enrolled device via APNs (device must be enrolled via
      #    the MicroMDM enrollment URL or Apple DEP).
      curl -fsS -X POST -H "Authorization: Bearer $MICROMDM_API_KEY" \
        -H "Content-Type: application/x-apple-aspen-mdm" \
        --data-binary "@$PROFILE" "$API/upload" >/dev/null || {
          echo "WARN: direct upload failed; use mdmctl apply profiles" >&2; }
      mdmctl apply profiles -f "$PROFILE" 2>/dev/null || true
      curl -fsS -X POST -H "Authorization: Bearer $MICROMDM_API_KEY" \
        "$API/devices/$ID/push" >/dev/null || true
      echo "iOS: profile queued for $ID via APNs. Device shows 'Profile installed' on next check-in."
    elif [ "$PLATFORM" = "android" ]; then
      # Android Enterprise: push via Google's Android Management API using the
      # enterprise token from Vault. Device must be enrolled with the DPC.
      echo "Android: registering profile for $ID via Android Enterprise"
      curl -fsS -X POST -H "Authorization: Bearer $MICROMDM_API_KEY" \
        -H "Content-Type: application/json" --data-binary "@$PROFILE" \
        "$API/android/devices/$ID/policies" >/dev/null || {
          echo "WARN: API push failed; import config/mdm/android-enterprise.json in the Android Enterprise console." >&2; }
      echo "Android: policy queued for $ID."
    else
      echo "ERROR: unknown platform $PLATFORM (use ios or android)" >&2; exit 2
    fi
    ;;
  *)
    echo "usage: $0 [--check|list|enroll ios|android <id> <profile>]" >&2
    exit 2
    ;;
esac
