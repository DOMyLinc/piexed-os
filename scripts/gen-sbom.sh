#!/bin/sh
# Generate a simple SBOM (JSON) for a staged root filesystem.
# Usage: sh scripts/gen-sbom.sh <stage_dir> <output_json>

set -eu
STAGE="${1:?stage dir required}"
OUT="${2:?output path required}"

{
  echo '{'
  echo '  "name": "AEGIS-OS",'
  echo '  "version": "Titanium",'
  echo '  "format": "spdx-lite",'
  echo '  "generated": "'"$(date -u +%Y-%m-%dT%H:%M:%SZ)"'",'
  echo '  "files": ['
  first=1
  find "$STAGE" -type f -print0 | sort -z | while IFS= read -r -d '' f; do
    rel="${f#$STAGE/}"
    hash=$(sha256sum "$f" | awk '{print $1}')
    if [ "$first" = "1" ]; then first=0; else echo ','; fi
    printf '    {"path": "%s", "sha256": "%s"}' "$rel" "$hash"
  done
  echo ''
  echo '  ]'
  echo '}'
} > "$OUT"

echo "SBOM written to $OUT"
