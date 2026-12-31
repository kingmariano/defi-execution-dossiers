#!/usr/bin/env bash
# Guarded broadcast wrapper for EX-245. Requires explicit confirmation + own/private Cronos RPC.
set -euo pipefail
cd "$(dirname "$0")"
[ "${CONFIRM_BROADCAST:-NO}" = "YES_I_UNDERSTAND_EX245" ] || { echo "ABORT: export CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX245"; exit 1; }
[ -n "${PRIVATE_RPC_URL:-}${BROADCAST_RPC_URL:-}" ] || { echo "ABORT: set PRIVATE_RPC_URL or BROADCAST_RPC_URL (own/private Cronos RPC)"; exit 1; }
exec ./run.sh --broadcast
