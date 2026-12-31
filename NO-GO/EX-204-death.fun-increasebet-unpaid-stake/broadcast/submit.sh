#!/usr/bin/env bash
# Guarded submitter for unsigned_tx.json (NO-GO audit only). Dry-run default.
# Broadcasting requires --broadcast + CONFIRM_BROADCAST=YES + OVERRIDE_NOGO=YES + PRIVATE_KEY env.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TX_JSON="${TX_JSON:-${SCRIPT_DIR}/unsigned_tx.json}"
RPC_URL="${PRIVATE_RPC_URL:-${RPC_URL:-https://api.mainnet.abs.xyz}}"
CHAIN=$(cast chain-id --rpc-url "$RPC_URL")
if [[ "$CHAIN" != "2741" ]]; then echo "ABORT: chain id $CHAIN != 2741" >&2; exit 3; fi
FROM=$(jq -r '.from // empty' "$TX_JSON")
TO=$(jq -r '.to // empty' "$TX_JSON")
VALUE=$(jq -r '.value // "0x0"' "$TX_JSON")
DATA=$(jq -r '.data // empty' "$TX_JSON")
if [[ -z "$TO" || -z "$DATA" ]]; then echo "ABORT: empty tx data" >&2; exit 2; fi
echo "preflight: chain=2741 from=$FROM to=$TO value=$VALUE data_len=${#DATA} (NO-GO: residual dust, expired sig)"
if ! cast estimate "$TO" "$DATA" --value "$VALUE" --from "$FROM" --rpc-url "$RPC_URL" >/dev/null 2>&1; then
  echo "note: eth_estimateGas reverts (expected: SignatureExpired / settled game)" >&2
fi
if [[ "${1:-}" != "--broadcast" ]]; then echo "DRY-RUN COMPLETE: no transaction broadcast (NO-GO)"; exit 0; fi
if [[ "${CONFIRM_BROADCAST:-}" != "YES" ]]; then echo "ABORT: --broadcast requires CONFIRM_BROADCAST=YES" >&2; exit 7; fi
if [[ "${OVERRIDE_NOGO:-}" != "YES" && "${OVERRIDE_NOGO:-}" != "true" ]]; then echo "ABORT: NO-GO; set OVERRIDE_NOGO=YES only for audit" >&2; exit 8; fi
if [[ -z "${PRIVATE_KEY:-}" ]]; then echo "ABORT: PRIVATE_KEY env required" >&2; exit 2; fi
if [[ "$RPC_URL" == *"dkey="* || "$RPC_URL" == *"apikey="* || "$RPC_URL" == *"/v2/"* ]]; then echo "ABORT: key-bearing URL refused" >&2; exit 7; fi
cast send "$TO" "$DATA" --value "$VALUE" --private-key "$PRIVATE_KEY" --rpc-url "$RPC_URL" --chain 2741 --async
