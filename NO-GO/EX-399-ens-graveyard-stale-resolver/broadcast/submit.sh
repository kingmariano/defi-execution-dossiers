#!/usr/bin/env bash
# EX-399 guarded submitter wrapper. `--send` maps to run.sh --broadcast (same gates:
# CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX399, PRIVATE_KEY, PRIVATE_RPC_URL, NAME_LABEL). Default dry-run.
set -euo pipefail
cd "$(dirname "$0")"
if [ "${1:-}" = "--send" ]; then
  shift
  exec ./run.sh --broadcast "$@"
fi
exec ./run.sh "$@"
