#!/usr/bin/env bash
# Guarded broadcast wrapper for EX-244. Requires explicit confirmation + private/configured RPC.
set -euo pipefail
cd "$(dirname "$0")"
STAGE="${1:-stake}"
[ "${CONFIRM_BROADCAST:-NO}" = "YES_I_UNDERSTAND_EX244" ] || { echo "ABORT: export CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX244"; exit 1; }
[ -n "${PRIVATE_RPC_URL:-}${BROADCAST_RPC_URL:-}" ] || { echo "ABORT: set PRIVATE_RPC_URL or BROADCAST_RPC_URL (e.g. Flashbots Protect REDACTED / MEV Blocker https://rpc.mevblocker.io)"; exit 1; }
exec ./run.sh "$STAGE" --broadcast
