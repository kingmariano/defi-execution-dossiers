#!/usr/bin/env bash
# Guarded broadcast wrapper for EX-20. Requires explicit confirm env and implies --broadcast.
set -euo pipefail
cd "$(dirname "$0")"
if [ "${CONFIRM_BROADCAST:-}" != "YES_EX20_BSC" ]; then
  echo "ABORT: set CONFIRM_BROADCAST=YES_EX20_BSC (and export RPC_URL/PRIVATE_KEY) before submit.sh"
  exit 1
fi
ACTION="${1:-enter}"
if [ $# -gt 0 ]; then shift; fi
exec ./run.sh "$ACTION" --broadcast "$@"
