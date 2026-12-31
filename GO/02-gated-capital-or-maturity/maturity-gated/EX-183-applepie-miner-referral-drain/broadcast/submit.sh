#!/usr/bin/env bash
# Guarded broadcast wrapper for EX-183. Requires explicit confirm env; implies --broadcast.
set -euo pipefail
cd "$(dirname "$0")"
[ "${CONFIRM_BROADCAST:-}" = "YES_EX183_BSC" ] || { echo "ABORT: set CONFIRM_BROADCAST=YES_EX183_BSC and export RPC_URL/PRIVATE_KEY"; exit 1; }
ACTION="${1:-deposit}"
if [ $# -gt 0 ]; then shift; fi
exec ./run.sh "$ACTION" --broadcast "$@"
