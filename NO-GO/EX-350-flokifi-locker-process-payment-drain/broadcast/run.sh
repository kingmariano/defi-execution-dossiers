#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
: "${RPC_URL:?set RPC_URL to a BSC RPC endpoint (env only; do not embed API keys in files)}"
ACTUAL_CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
if [ "$ACTUAL_CHAIN_ID" != "56" ]; then
  echo "ABORT: chain id $ACTUAL_CHAIN_ID != 56 (BSC)" >&2
  exit 1
fi
echo "DRY RUN / simulation only (no --broadcast). Set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX350_NO_GO and use submit.sh to broadcast."
forge script script/EX350ProcessPayment.s.sol:EX350ProcessPayment --rpc-url "$RPC_URL" -vvvv
