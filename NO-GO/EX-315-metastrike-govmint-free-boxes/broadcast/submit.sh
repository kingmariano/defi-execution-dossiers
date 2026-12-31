#!/usr/bin/env bash
# Guarded raw-tx submitter for unsigned_tx.json. Default = dry-run only.
set -euo pipefail
cd "$(dirname "$0")"
RPC_URL="${RPC_URL:-https://bsc-dataseed.bnbchain.org}"
MODE="dry"
if [ "${1:-}" = "--broadcast" ]; then MODE="broadcast"; fi
TX="${2:-unsigned_tx.json}"
TO=$(jq -r .to "$TX"); DATA=$(jq -r .data "$TX"); VALUE=$(jq -r .value "$TX"); GAS=$(jq -r .gas "$TX"); GP=$(jq -r .gasPrice "$TX")
if [ "$MODE" = "dry" ]; then
  echo "[dry-run] to=$TO value=$VALUE gas=$GAS gasPrice=$GP"
  echo "calldata=$DATA"
  echo "Preflight example: cast call $TO 'govMintBatch(address,uint256[],uint256[])' 0x000000000000000000000000000000000000bEEF '[0,1,2]' '[9897,9967,9966]' --rpc-url $RPC_URL"
  echo "No transaction sent."
  exit 0
fi
[ "${CONFIRM_BROADCAST:-}" = "YES" ] || { echo "Refusing broadcast: set CONFIRM_BROADCAST=YES"; exit 2; }
: "${PRIVATE_KEY:?PRIVATE_KEY required}"
: "${RPC_URL:?RPC_URL required}"
cast send --rpc-url "$RPC_URL" --private-key "$PRIVATE_KEY" --legacy --gas-price "$GP" --gas-limit "$GAS" --value "$VALUE" "$TO" --data "$DATA"
