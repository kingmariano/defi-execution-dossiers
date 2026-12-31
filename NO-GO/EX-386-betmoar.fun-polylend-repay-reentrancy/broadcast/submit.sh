#!/usr/bin/env bash
# Guarded submitter for EX-386 unsigned_txs.json (Polygon chain id 137).
# Dry-run default; --broadcast requires CONFIRM_BROADCAST=YES and PRIVATE_KEY env.
# NO-GO current state: aborts unless ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_NO_GO.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TX_JSON="${TX_JSON:-${SCRIPT_DIR}/unsigned_txs.json}"
RPC_URL="${PRIVATE_RPC_URL:-${RPC_URL:-https://polygon.gateway.tenderly.co}}"
INDEX="${INDEX:-0}"
CHAIN=$(cast chain-id --rpc-url "$RPC_URL")
[[ "$CHAIN" == "137" ]] || { echo "ABORT: chain id $CHAIN != 137" >&2; exit 3; }
TO=$(jq -r ".transactions[$INDEX].to // empty" "$TX_JSON")
DATA=$(jq -r ".transactions[$INDEX].data // empty" "$TX_JSON")
VALUE=$(jq -r ".transactions[$INDEX].value_hex // \"0x0\"" "$TX_JSON")
[[ -n "$DATA" ]] || { echo "ABORT: bad INDEX=$INDEX or empty data" >&2; exit 2; }
echo "preflight: tx#$INDEX to=$TO value=$VALUE data_len=${#DATA}"
if [[ "${1:-}" != "--broadcast" ]]; then echo "DRY-RUN COMPLETE: no transaction broadcast"; exit 0; fi
[[ "${CONFIRM_BROADCAST:-}" == "YES" ]] || { echo "ABORT: --broadcast requires CONFIRM_BROADCAST=YES" >&2; exit 7; }
[[ "${ACKNOWLEDGE_NO_GO:-}" == "YES_I_UNDERSTAND_NO_GO" ]] || { echo "ABORT: NO-GO package requires ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_NO_GO" >&2; exit 7; }
[[ -n "${PRIVATE_KEY:-}" ]] || { echo "ABORT: PRIVATE_KEY env required" >&2; exit 2; }
if [[ "$RPC_URL" == *"dkey="* || "$RPC_URL" == *"apikey="* || "$RPC_URL" == *"/v2/"* ]]; then echo "ABORT: key-bearing URL refused" >&2; exit 7; fi
if [[ -z "$TO" || "$TO" == "<"* ]]; then echo "ABORT: unsigned template contains placeholder to=$TO; use run.sh --broadcast for deploy+attack" >&2; exit 2; fi
cast send "$TO" --data "$DATA" --value "$VALUE" --private-key "$PRIVATE_KEY" --rpc-url "$RPC_URL" --chain 137 --async
