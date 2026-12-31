#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
: "${RPC_URL:?set RPC_URL to an Arbitrum One RPC endpoint (env only; do not embed API keys in files)}"
ACTUAL_CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
if [ "$ACTUAL_CHAIN_ID" != "42161" ]; then
  echo "ABORT: chain id $ACTUAL_CHAIN_ID != 42161 (Arbitrum One)" >&2
  exit 1
fi
echo "DRY RUN / simulation only (no --broadcast). Set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX351_NO_GO and use submit.sh to broadcast."
forge script script/EX351SellShares.s.sol:EX351SellShares --rpc-url "$RPC_URL" -vvvv
