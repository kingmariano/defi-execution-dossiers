#!/usr/bin/env bash
# Explicit guarded submit wrapper for EX-18 (NO-GO without a victim).
set -euo pipefail
cd "$(dirname "$0")"
if [ "${1:-}" = "--broadcast" ]; then
  [ "${CONFIRM_BROADCAST:-NO}" = "YES" ] || { echo "ABORT: CONFIRM_BROADCAST=YES required" >&2; exit 1; }
  [ "${VICTIM_CONFIRMED:-NO}" = "YES" ] || { echo "ABORT: VICTIM_CONFIRMED=YES (live victim buyPosition tx) required" >&2; exit 1; }
  [ -n "${PRIVATE_KEY:-}" ] || { echo "ABORT: PRIVATE_KEY env required" >&2; exit 1; }
  exec ./run.sh --broadcast
fi
exec ./run.sh
