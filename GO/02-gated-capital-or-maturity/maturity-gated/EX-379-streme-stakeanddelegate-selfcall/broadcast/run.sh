#!/usr/bin/env bash
# Default is DRY-RUN/simulation (no --broadcast). Broadcast only via submit.sh with CONFIRM_BROADCAST=YES.
set -euo pipefail
cd "$(dirname "$0")"
: "${RPC_URL:?set RPC_URL to a Base mainnet RPC (chain id 8453)}"
export PHASE="${PHASE:-setup}"
ACTUAL_CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
if [ "$ACTUAL_CHAIN_ID" != "8453" ]; then echo "ABORT: chain id $ACTUAL_CHAIN_ID != 8453" >&2; exit 1; fi
if [ "$PHASE" = "setup" ]; then
  if [ -n "${PRIVATE_KEY:-}" ]; then
    forge script script/StremeExecute.s.sol:StremeExecute --rpc-url "$RPC_URL" -vv
  else
    echo "No PRIVATE_KEY set -> local simulation with placeholder sender (no signing)."
    forge script script/StremeExecute.s.sol:StremeExecute --rpc-url "$RPC_URL" -vv
  fi
else
  : "${FARMER_ADDRESS:?set FARMER_ADDRESS from PHASE=setup output for harvest}"
  forge script script/StremeExecute.s.sol:StremeExecute --rpc-url "$RPC_URL" -vv
fi
