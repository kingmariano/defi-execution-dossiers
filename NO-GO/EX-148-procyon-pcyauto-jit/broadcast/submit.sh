#!/usr/bin/env bash
# Guarded submit wrapper for EX-148. Defaults to dry-run. Broadcast requires explicit flags
# and env confirmation (CONFIRM_BROADCAST=YES, ACKNOWLEDGE_NO_GO=YES_BELOW_5USD_THRESHOLD, PRIVATE_KEY).
set -euo pipefail
cd "$(dirname "$0")"
if [[ "${1:-}" == "--broadcast" ]]; then
  shift
  [[ "${CONFIRM_BROADCAST:-NO}" == "YES" ]] || { echo "ABORT: CONFIRM_BROADCAST=YES required" >&2; exit 1; }
  [[ "${ACKNOWLEDGE_NO_GO:-NO}" == "YES_BELOW_5USD_THRESHOLD" ]] || { echo "ABORT: ACKNOWLEDGE_NO_GO=YES_BELOW_5USD_THRESHOLD required" >&2; exit 1; }
  [[ -n "${PRIVATE_KEY:-}" ]] || { echo "ABORT: PRIVATE_KEY env required" >&2; exit 1; }
  exec ./run.sh --broadcast "$@"
fi
exec ./run.sh --dry-run "$@"
