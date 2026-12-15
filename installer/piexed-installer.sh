#!/bin/sh
# Compatibility entry point for older image scripts.
exec sh "$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)/aegis-installer.sh" "$@"
