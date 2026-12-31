#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
RPC_URL="${RPC_URL:?Set RPC_URL (Robinhood Chain 4663 RPC)}"
export RPC_URL
CONFIRM="YES_I_UNDERSTAND_EX354_BROADCAST"
SCRIPT="script/Sandwich.s.sol:SandwichScript"
echo "== EX-354 bow.fun slot-3 launch dev-buy sandwich (NO-GO; dry-run default) =="
CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
if [[ "$CHAIN_ID" != "4663" ]]; then echo "ABORT: chain id $CHAIN_ID != 4663"; exit 1; fi
if [[ "${CONFIRM_BROADCAST:-}" == "$CONFIRM" ]]; then
  if [[ -z "${PRIVATE_KEY:-}" ]]; then echo "ABORT: PRIVATE_KEY env required for broadcast"; exit 2; fi
  if [[ -z "${ACTION:-}" ]]; then echo "ABORT: ACTION env required (deploy|buy|sell)"; exit 2; fi
  echo "WARNING: broadcasting EX-354 action=$ACTION. NO live victim/pending mempool route exists; verify manually."
  forge script "$SCRIPT" --rpc-url "$RPC_URL" --broadcast -vvvv
else
  echo "DRY-RUN mode (default): preflight reads only; no transaction sent."
  echo "Do NOT broadcast: Robinhood Chain mempool is private; kill condition requires external victim launch."
  forge script "$SCRIPT" --rpc-url "$RPC_URL" -vvvv
fi
