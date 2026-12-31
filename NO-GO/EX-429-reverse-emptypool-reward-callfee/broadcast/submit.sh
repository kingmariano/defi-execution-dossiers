#!/usr/bin/env bash
set -euo pipefail
# Thin wrapper preserving dry-run default and broadcast guards.
exec "$(cd "$(dirname "$0")" && pwd)/run.sh" "$@"
