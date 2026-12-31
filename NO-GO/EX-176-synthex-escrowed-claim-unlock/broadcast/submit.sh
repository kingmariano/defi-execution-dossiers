#!/usr/bin/env bash
# Alternative guarded submitter for the unsigned_tx.json claim template (EX-176).
# Preflight + dry-run default. Broadcasting requires --broadcast AND CONFIRM_BROADCAST=YES.
# Uses PRIVATE_KEY from env only; never stores keys. Preferred path: run.sh.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TX_JSON="${TX_JSON:-${SCRIPT_DIR}/unsigned_txs.json}"
RPC_URL="${RPC_URL:-https://arb1.arbitrum.io/rpc}"
CHAIN=$(cast chain-id --rpc-url "$RPC_URL")
if [[ "$CHAIN" != "42161" ]]; then
  echo "ABORT: chain id $CHAIN != 42161" >&2; exit 3
fi

# Preflight live state
ESSYX=0xd4b3e086ad2132aCFd51b692ee3c58DA84218888
REQ=0xfc2b6bc93d57f826632c4b23b260873b3a01c12dae7b2fd93b1f5e7de03d05f4
UNLOCKED=$(cast call "$ESSYX" "unlocked(bytes32)(uint256)" "$REQ" --rpc-url "$RPC_URL" | awk '{print $1}')
if [[ "$UNLOCKED" == "0" ]]; then
  echo "ABORT: unlocked(requestId) == 0 (already claimed/not mature)" >&2; exit 4
fi

FROM=$(jq -r '.from // empty' "$TX_JSON")
TO=$(jq -r '.to // empty' "$TX_JSON")
VALUE=$(jq -r '.value // "0x0"' "$TX_JSON")
DATA=$(jq -r '.data // empty' "$TX_JSON")
if [[ -z "$TO" || -z "$DATA" || -z "$FROM" || "$FROM" == *"bEEF"* || "$FROM" == *"REPLACE"* ]]; then
  echo "ABORT: edit unsigned_txs.json 'from' to your address and ensure to/data are present" >&2; exit 2
fi
echo "preflight: chain=42161 from=$FROM to=$TO value=$VALUE unlockedWei=$UNLOCKED data_len=${#DATA}"
echo "preflight: WARNING NO-GO economics: realizable value \$0 (no SYX market); gas ~\$0.005 out of pocket."
if ! cast estimate "$TO" "$DATA" --from "$FROM" --rpc-url "$RPC_URL" >/dev/null 2>&1; then
  echo "note: eth_estimateGas failed/simulated revert; inspect before any broadcast" >&2
fi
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
cast send "$TO" "$DATA" --value "$VALUE" --private-key "$PRIVATE_KEY" --rpc-url "$RPC_URL" --chain 42161 --async
