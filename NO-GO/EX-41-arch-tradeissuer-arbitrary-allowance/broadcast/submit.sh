#!/usr/bin/env bash
# Guarded submit wrapper for EX-41. Defaults to run.sh --dry-run.
# Broadcasting requires explicit --broadcast, CONFIRM_BROADCAST=YES,
# ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_BELOW_5USD, and PRIVATE_KEY in the environment.
set -euo pipefail
cd "$(dirname "$0")"
if [[ "${1:-}" == "--broadcast" ]]; then
  shift
  [[ "${CONFIRM_BROADCAST:-NO}" == "YES" ]] || { echo "ABORT: CONFIRM_BROADCAST=YES required" >&2; exit 1; }
  [[ "${ACKNOWLEDGE_NO_GO:-NO}" == "YES_I_UNDERSTAND_BELOW_5USD" ]] || { echo "ABORT: ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_BELOW_5USD required (NO-GO)" >&2; exit 1; }
  [[ -n "${PRIVATE_KEY:-}" ]] || { echo "ABORT: PRIVATE_KEY env required" >&2; exit 1; }
  exec ./run.sh --broadcast "$@"
fi
exec ./run.sh --dry-run "$@"
