#!/usr/bin/env bash
# Guarded submitter for broadcast/unsigned_tx.json. Default = dry-run only.
set -euo pipefail
cd "$(dirname "$0")"
MODE="dry"
if [ "${1:-}" = "--broadcast" ]; then MODE="broadcast"; fi
TX="${2:-unsigned_tx.json}"
TO=$(jq -r .to "$TX"); DATA=$(jq -r .data "$TX"); VALUE=$(jq -r .value "$TX"); GAS=$(jq -r .gas "$TX")
if [ "$MODE" = "dry" ]; then
  echo "[dry-run] to=$TO value=$VALUE gas=$GAS data=$DATA"
  echo "Run cast estimate / cast call with RPC_URL; not broadcasting."
  exit 0
fi
[ "${CONFIRM_BROADCAST:-}" = "YES" ] || { echo "Refusing broadcast: set CONFIRM_BROADCAST=YES"; exit 2; }
: "${PRIVATE_KEY:?PRIVATE_KEY required}"
: "${RPC_URL:?RPC_URL required}"
cast send --rpc-url "$RPC_URL" --private-key "$PRIVATE_KEY" --value "$VALUE" --gas-limit "$GAS" "$TO" --data "$DATA"
