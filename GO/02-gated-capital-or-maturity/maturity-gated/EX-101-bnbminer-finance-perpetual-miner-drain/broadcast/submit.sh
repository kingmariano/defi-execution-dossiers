#!/usr/bin/env bash
set -euo pipefail
# Thin wrapper preserving the default dry-run guard.
exec "$(cd "$(dirname "$0")" && pwd)/run.sh" "$@"
