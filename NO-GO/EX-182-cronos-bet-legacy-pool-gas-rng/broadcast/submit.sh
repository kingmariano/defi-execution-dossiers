#!/usr/bin/env bash
# Guarded broadcast wrapper for EX-182. Requires explicit confirm env; implies --broadcast.
set -euo pipefail
cd "$(dirname "$0")"
[ "${CONFIRM_BROADCAST:-}" = "YES_EX182_CRONOS" ] || { echo "ABORT: set CONFIRM_BROADCAST=YES_EX182_CRONOS and export RPC_URL/PRIVATE_KEY"; exit 1; }
exec ./run.sh broadcast --broadcast "$@"
