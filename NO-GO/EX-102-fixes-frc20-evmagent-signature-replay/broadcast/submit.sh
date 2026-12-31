#!/usr/bin/env bash
set -euo pipefail
# Thin wrapper; default is --dry-run preflight. Broadcast is opt-in with --broadcast + CONFIRM_BROADCAST=YES.
exec "$(cd "$(dirname "$0")" && pwd)/run.sh" "$@"
