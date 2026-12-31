#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
: "${RPC_URL:?set RPC_URL to a Base mainnet RPC (chain id 8453)}"
: "${PRIVATE_KEY:?set PRIVATE_KEY in env (never passed on command line)}"
export PHASE="${PHASE:?set PHASE=setup or PHASE=harvest}"
if [ "${CONFIRM_BROADCAST:-NO}" != "YES" ]; then
  echo "REFUSING TO BROADCAST: set CONFIRM_BROADCAST=YES explicitly after reviewing dry-run output." >&2
  exit 1
fi
ACTUAL_CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
if [ "$ACTUAL_CHAIN_ID" != "8453" ]; then echo "ABORT: chain id $ACTUAL_CHAIN_ID != 8453" >&2; exit 1; fi
if [ "$PHASE" = "harvest" ]; then : "${FARMER_ADDRESS:?set FARMER_ADDRESS}"; fi
forge script script/StremeExecute.s.sol:StremeExecute --rpc-url "$RPC_URL" --broadcast -vv
