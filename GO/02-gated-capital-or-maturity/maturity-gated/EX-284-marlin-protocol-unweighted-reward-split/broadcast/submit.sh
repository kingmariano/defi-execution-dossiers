#!/usr/bin/env bash
# EX-284 guarded broadcast wrapper. Requires explicit confirmation env variable.
set -euo pipefail
cd "$(dirname "$0")"
[ "${CONFIRM_BROADCAST:-}" = "YES_EX284_ARB" ] || { echo "ABORT: set CONFIRM_BROADCAST=YES_EX284_ARB and export RPC_URL/PRIVATE_KEY"; exit 1; }
ACTION="${1:-dry-run}"; shift || true
exec ./run.sh "$ACTION" --broadcast "$@"
