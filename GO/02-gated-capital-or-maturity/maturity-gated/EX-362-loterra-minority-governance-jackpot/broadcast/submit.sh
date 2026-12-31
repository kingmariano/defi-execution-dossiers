#!/usr/bin/env bash
# Broadcast-only wrapper for EX-362. Requires explicit confirmation and env key; never prints keys.
set -euo pipefail
cd "$(dirname "$0")"
STAGE="${1:-}"
[ -n "$STAGE" ] || { echo "usage: ./submit.sh <stage>"; exit 2; }
[ "${CONFIRM_BROADCAST:-}" = "YES_I_UNDERSTAND_EX362" ] || { echo "ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX362"; exit 1; }
[ -n "${PRIVATE_KEY:-}${MNEMONIC:-}" ] || { echo "ABORT: set PRIVATE_KEY or MNEMONIC in env"; exit 1; }
[ -n "${TERRA_RPC_URL:-}" ] || { echo "ABORT: set TERRA_RPC_URL (Terra Classic RPC)"; exit 1; }
[ -n "${TERRA_LCD_URL:-}" ] || { echo "ABORT: set TERRA_LCD_URL (Terra Classic LCD)"; exit 1; }
./run.sh "$STAGE" --broadcast
