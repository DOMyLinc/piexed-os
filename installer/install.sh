#!/bin/sh
# Compatibility entry point. The installer is aegis-installer.sh.
exec sh "$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)/aegis-installer.sh" "$@"
