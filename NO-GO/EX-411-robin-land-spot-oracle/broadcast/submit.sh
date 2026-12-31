#!/usr/bin/env bash
# Guarded submitter for individual unsigned_txs.json entries (NO-GO audit reproduction).
# Dry-run by default; --broadcast requires CONFIRM_BROADCAST=YES,
# ACKNOWLEDGE_NEGATIVE_EV=YES and PRIVATE_KEY env. Never store keys.
# Usage: INDEX=0 ./submit.sh           # dry-run estimate
#        INDEX=0 ./submit.sh --broadcast
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TX_JSON="${TX_JSON:-${SCRIPT_DIR}/unsigned_txs.json}"
RPC_URL="${PRIVATE_RPC_URL:-${RPC_URL:-https://rpc.mainnet.chain.robinhood.com}}"
INDEX="${INDEX:-0}"
if [[ "$RPC_URL" == *"dkey="* || "$RPC_URL" == *"apikey="* || "$RPC_URL" == *"/v2/"* ]]; then
  echo "ABORT: key-bearing RPC URL refused" >&2; exit 7
fi
CHAIN=$(cast chain-id --rpc-url "$RPC_URL")
if [[ "$CHAIN" != "4663" ]]; then echo "ABORT: chain id $CHAIN != 4663" >&2; exit 3; fi
FROM=$(jq -r ".txs[$INDEX].from // empty" "$TX_JSON")
TO=$(jq -r ".txs[$INDEX].to // empty" "$TX_JSON")
VALUE=$(jq -r ".txs[$INDEX].value // \"0x0\"" "$TX_JSON")
DATA=$(jq -r ".txs[$INDEX].data // empty" "$TX_JSON")
STAGE=$(jq -r ".txs[$INDEX].stage // \"\"" "$TX_JSON")
if [[ -z "$DATA" ]]; then echo "ABORT: bad INDEX=$INDEX or empty tx data" >&2; exit 2; fi
echo "preflight: tx#$INDEX stage=$STAGE from=$FROM to=${TO:-<create>} value=$VALUE data_len=${#DATA}"
if [[ "${1:-}" != "--broadcast" ]]; then echo "DRY-RUN COMPLETE: no transaction broadcast"; exit 0; fi
if [[ "${CONFIRM_BROADCAST:-}" != "YES" ]]; then echo "ABORT: --broadcast requires CONFIRM_BROADCAST=YES" >&2; exit 7; fi
if [[ "${ACKNOWLEDGE_NEGATIVE_EV:-}" != "YES" ]]; then echo "ABORT: NO-GO package requires ACKNOWLEDGE_NEGATIVE_EV=YES" >&2; exit 7; fi
if [[ -z "${PRIVATE_KEY:-}" ]]; then echo "ABORT: PRIVATE_KEY env required" >&2; exit 2; fi
if [[ -z "$TO" || "$TO" == "null" ]]; then
  cast send --create "$DATA" --value "$VALUE" --private-key "$PRIVATE_KEY" --rpc-url "$RPC_URL" --chain 4663 --async
else
  cast send "$TO" "$DATA" --value "$VALUE" --private-key "$PRIVATE_KEY" --rpc-url "$RPC_URL" --chain 4663 --async
fi
