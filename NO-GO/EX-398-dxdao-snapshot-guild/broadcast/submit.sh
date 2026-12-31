#!/usr/bin/env bash
# EX-398 guarded submitter wrapper. `--send` maps to run.sh --broadcast (same gates:
# CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX398, PRIVATE_KEY, PRIVATE_RPC_URL). Default dry-run.
set -euo pipefail
cd "$(dirname "$0")"
if [ "${1:-}" = "--send" ]; then
  shift
  exec ./run.sh --broadcast "$@"
fi
exec ./run.sh "$@"
