#!/usr/bin/env bash
# Guarded submitter for EX-387 unsigned_txs.json (BSC chain id 56).
# Dry-run default; --broadcast requires CONFIRM_BROADCAST=YES and PRIVATE_KEY env.
# Use run.sh --broadcast for the stateful approve/buy/compound/sell flow.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TX_JSON="${TX_JSON:-${SCRIPT_DIR}/unsigned_txs.json}"
RPC_URL="${PRIVATE_RPC_URL:-${RPC_URL:-https://bsc-mainnet.public.blastapi.io}}"
INDEX="${INDEX:-0}"
CHAIN=$(cast chain-id --rpc-url "$RPC_URL")
[[ "$CHAIN" == "56" ]] || { echo "ABORT: chain id $CHAIN != 56" >&2; exit 3; }
TO=$(jq -r ".transactions[$INDEX].to // empty" "$TX_JSON")
DATA=$(jq -r ".transactions[$INDEX].data // empty" "$TX_JSON")
VALUE=$(jq -r ".transactions[$INDEX].value_hex // \"0x0\"" "$TX_JSON")
[[ -n "$TO" && -n "$DATA" ]] || { echo "ABORT: bad INDEX=$INDEX or empty tx" >&2; exit 2; }
echo "preflight: tx#$INDEX to=$TO value=$VALUE data_len=${#DATA}"
if [[ "${1:-}" != "--broadcast" ]]; then echo "DRY-RUN COMPLETE: no transaction broadcast"; exit 0; fi
[[ "${CONFIRM_BROADCAST:-}" == "YES" ]] || { echo "ABORT: --broadcast requires CONFIRM_BROADCAST=YES" >&2; exit 7; }
[[ -n "${PRIVATE_KEY:-}" ]] || { echo "ABORT: PRIVATE_KEY env required" >&2; exit 2; }
if [[ "$RPC_URL" == *"dkey="* || "$RPC_URL" == *"apikey="* || "$RPC_URL" == *"/v2/"* ]]; then echo "ABORT: key-bearing URL refused" >&2; exit 7; fi
if [[ "$TO" == "<"* ]]; then echo "ABORT: placeholder to=$TO; use run.sh --broadcast" >&2; exit 2; fi
cast send "$TO" --data "$DATA" --value "$VALUE" --private-key "$PRIVATE_KEY" --rpc-url "$RPC_URL" --chain 56 --async
