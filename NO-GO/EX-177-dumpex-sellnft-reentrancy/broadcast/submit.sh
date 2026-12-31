#!/usr/bin/env bash
# Alternative guarded submitter for unsigned_txs.json templates (EX-177).
# Preflight + dry-run default. Broadcasting requires --broadcast AND CONFIRM_BROADCAST=YES.
# Uses PRIVATE_KEY from env only; never stores keys. Preferred path: run.sh STAGE=1/2.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TX_JSON="${TX_JSON:-${SCRIPT_DIR}/unsigned_txs.json}"
RPC_URL="${RPC_URL:-https://rpc.gnosischain.com}"
CHAIN=$(cast chain-id --rpc-url "$RPC_URL")
if [[ "$CHAIN" != "100" && "$CHAIN" != "42161" && "$CHAIN" != "25" && "$CHAIN" != "56" && "$CHAIN" != "8453" && "$CHAIN" != "250" && "$CHAIN" != "43114" ]]; then
  echo "ABORT: unsupported chain id $CHAIN" >&2; exit 3
fi

# Templates in unsigned_txs.json are for the Gnosis primary path; refuse other chains.
if [[ "$CHAIN" != "100" ]]; then
  echo "ABORT: unsigned_txs.json templates are for Gnosis chain 100 only; use run.sh for chain $CHAIN" >&2; exit 3
fi
DUMP=0x35629b4749e0bF0396A11bD626CeD54c6A4c2F55
BAL_WEI=$(cast balance "$DUMP" --rpc-url "$RPC_URL")
if [[ "$BAL_WEI" == "0" ]]; then
  echo "ABORT: DumpEX Gnosis balance is 0 (already drained)" >&2; exit 4
fi

STAGE=$(jq -r '.stage // empty' "$TX_JSON")
FROM=$(jq -r '.from // empty' "$TX_JSON")
TO=$(jq -r '.to // empty' "$TX_JSON")
VALUE=$(jq -r '.value // "0x0"' "$TX_JSON")
DATA=$(jq -r '.data // empty' "$TX_JSON")
if [[ -z "$STAGE" || -z "$FROM" || -z "$DATA" || "$FROM" == *"bEEF"* || "$FROM" == *"REPLACE"* ]]; then
  echo "ABORT: edit unsigned_txs.json fields (from/to/data/value) before use" >&2; exit 2
fi
echo "preflight: chain=100 dumpEX=$DUMP balanceWei=$BAL_WEI stage=$STAGE from=$FROM to=${TO:-<create>} value=$VALUE data_len=${#DATA}"
echo "preflight: NO-GO economics: max net ~\$1.00 Gnosis; do not broadcast unless accepting dust/NO-GO."
if [[ "${1:-}" != "--broadcast" ]]; then
  echo "DRY-RUN COMPLETE: no transaction broadcast."
  exit 0
fi
if [[ "${CONFIRM_BROADCAST:-}" != "YES" ]]; then
  echo "ABORT: --broadcast requires CONFIRM_BROADCAST=YES" >&2; exit 7
fi
if [[ -z "${PRIVATE_KEY:-}" ]]; then
  echo "ABORT: PRIVATE_KEY env var required to sign" >&2; exit 2
fi
if [[ -n "${PRIVATE_RPC_URL:-}" ]]; then RPC_URL="$PRIVATE_RPC_URL"; fi
if [[ -n "$TO" ]]; then
  cast send "$TO" "$DATA" --value "$VALUE" --private-key "$PRIVATE_KEY" --rpc-url "$RPC_URL" --chain 100 --async
else
  cast send --create "$DATA" --value "$VALUE" --private-key "$PRIVATE_KEY" --rpc-url "$RPC_URL" --chain 100 --async
fi
