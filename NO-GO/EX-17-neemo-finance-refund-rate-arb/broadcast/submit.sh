#!/usr/bin/env bash
# Explicit guarded submit wrapper for EX-17.
# Default delegates to run.sh dry-run. Broadcasting requires BOTH
#   CONFIRM_BROADCAST=YES and an explicit --broadcast argument.
set -euo pipefail
cd "$(dirname "$0")"
if [ "${1:-}" = "--broadcast" ]; then
  [ "${CONFIRM_BROADCAST:-NO}" = "YES" ] || { echo "ABORT: CONFIRM_BROADCAST=YES required" >&2; exit 1; }
  [ -n "${PRIVATE_KEY:-}" ] || { echo "ABORT: PRIVATE_KEY env required" >&2; exit 1; }
  exec ./run.sh --broadcast
fi
exec ./run.sh
