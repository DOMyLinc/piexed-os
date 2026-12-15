#!/bin/sh
# AEGIS-OS v5 — update pf GeoIP block table from a MaxMind GeoLite2 CSV.
# Usage: sh scripts/geoip-update.sh [countries csv] [out file]
# Default: block nothing until you provide a country list. Honest default:
# blocking whole countries causes false positives; use it only when required.

set -eu
CSV="${1:?MaxMind GeoLite2-Country-Blocks-IPv4.csv required}"
OUT="${2:-/etc/pf.geoip.block}"
COUNTRIES="${AEGIS_GEOIP_BLOCK:-}"   # comma-separated ISO codes, e.g. "RU,CN,KP,IR"

if [ -z "$COUNTRIES" ] || ! command -v python3 >/dev/null 2>&1; then
  echo "No AEGIS_GEOIP_BLOCK list set; leaving $OUT unchanged."
  exit 0
fi

python3 - "$CSV" "$OUT" "$COUNTRIES" <<'PY'
import csv, sys
csv_path, out_path, countries = sys.argv[1], sys.argv[2], set(sys.argv[3].split(","))
n = 0
with open(csv_path, newline="") as f, open(out_path, "w") as out:
    out.write("# Generated GeoIP block table\n")
    for row in csv.DictReader(f):
        if row.get("is_anonymous_proxy") == "1" or row.get("is_satellite_provider") == "1":
            pass
        if row.get("geoname_id") is None:
            continue
        # GeoLite2 country CSV uses geoname_id; join with Locations file is
        # required for ISO codes. This script expects a pre-resolved CSV with
        # an "iso_code" column (GeoIP2-Country-CSV or ipinfo export).
        code = row.get("iso_code") or row.get("country_iso_code") or ""
        if code in countries:
            out.write(row["network"] + "\n")
            n += 1
print(f"wrote {n} networks to {out_path}")
PY
