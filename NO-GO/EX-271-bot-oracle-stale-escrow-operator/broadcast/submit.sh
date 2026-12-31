#!/usr/bin/env bash
# EX-271 guarded submitter wrapper. `--send` maps to run.sh --broadcast (same gates:
# CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX271, PRIVATE_KEY, RPC_URL, PHASE). Default dry-run.
set -euo pipefail
cd "$(dirname "$0")"
if [ "${1:-}" = "--send" ]; then
  shift
  exec ./run.sh --broadcast "$@"
fi
exec ./run.sh "$@"
