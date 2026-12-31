#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
# Guarded submission wrapper. Two modes:
#  1) SIGNED_TX_FILE points to a raw signed tx hex file (created by your own signer/offline machine)
#  2) otherwise invokes run.sh --broadcast (script reads PRIVATE_KEY from env)
: "${RPC_URL:?set RPC_URL (Cronos mainnet, chain id 25)}"
[ "${CONFIRM_BROADCAST:-}" = "YES" ] || { echo "REFUSING: set CONFIRM_BROADCAST=YES to broadcast"; exit 1; }
if [ -n "${SIGNED_TX_FILE:-}" ]; then
  [ -f "$SIGNED_TX_FILE" ] || { echo "SIGNED_TX_FILE not found"; exit 1; }
  RAW="$(tr -d '\n\r ' < "$SIGNED_TX_FILE")"
  cast publish --rpc-url "$RPC_URL" "$RAW"
else
  : "${PRIVATE_KEY:?set PRIVATE_KEY in env or provide SIGNED_TX_FILE}"
  exec ./run.sh --broadcast
fi
