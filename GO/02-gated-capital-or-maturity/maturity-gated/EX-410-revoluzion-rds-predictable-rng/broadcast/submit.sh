#!/usr/bin/env bash
# Guarded submitter for individual unsigned_txs.json entries (alternative to run.sh).
# Dry-run by default; --broadcast requires CONFIRM_BROADCAST=YES and PRIVATE_KEY env.
# Usage: INDEX=0 ./submit.sh           # dry-run estimate for tx #0
#        INDEX=0 ./submit.sh --broadcast
# Private mempool: set PRIVATE_RPC_URL=https://privacy.bsc-rpc.com or
#   https://bscrpc.pancakeswap.finance or https://bsc.rpc.blxrbdn.com
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TX_JSON="${TX_JSON:-${SCRIPT_DIR}/unsigned_txs.json}"
RPC_URL="${PRIVATE_RPC_URL:-${RPC_URL:-https://bsc-rpc.publicnode.com}}"
INDEX="${INDEX:-0}"
if [[ "$RPC_URL" == *"dkey="* || "$RPC_URL" == *"apikey="* || "$RPC_URL" == *"/v2/"* ]]; then
  echo "ABORT: key-bearing RPC URL refused" >&2; exit 7
fi
CHAIN=$(cast chain-id --rpc-url "$RPC_URL")
if [[ "$CHAIN" != "56" ]]; then echo "ABORT: chain id $CHAIN != 56" >&2; exit 3; fi
FROM=$(jq -r ".txs[$INDEX].from // empty" "$TX_JSON")
TO=$(jq -r ".txs[$INDEX].to // empty" "$TX_JSON")
VALUE=$(jq -r ".txs[$INDEX].value // \"0x0\"" "$TX_JSON")
DATA=$(jq -r ".txs[$INDEX].data // empty" "$TX_JSON")
STAGE=$(jq -r ".txs[$INDEX].stage // \"\"" "$TX_JSON")
if [[ -z "$TO" || -z "$DATA" ]]; then echo "ABORT: bad INDEX=$INDEX or empty tx data" >&2; exit 2; fi
echo "preflight: tx#$INDEX stage=$STAGE from=$FROM to=$TO value=$VALUE data_len=${#DATA}"
if ! cast estimate "$TO" "$DATA" --value "$VALUE" --from "$FROM" --rpc-url "$RPC_URL" >/dev/null 2>&1; then
  echo "note: eth_estimateGas failed from sample address (fund sample wallet or regenerate calldata for your address)" >&2
fi
if [[ "${1:-}" != "--broadcast" ]]; then echo "DRY-RUN COMPLETE: no transaction broadcast"; exit 0; fi
if [[ "${CONFIRM_BROADCAST:-}" != "YES" ]]; then echo "ABORT: --broadcast requires CONFIRM_BROADCAST=YES" >&2; exit 7; fi
if [[ -z "${PRIVATE_KEY:-}" ]]; then echo "ABORT: PRIVATE_KEY env required" >&2; exit 2; fi
cast send "$TO" "$DATA" --value "$VALUE" --private-key "$PRIVATE_KEY" --rpc-url "$RPC_URL" --chain 56 --async
