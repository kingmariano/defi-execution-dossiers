#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
: "${RPC_URL:?set RPC_URL to the target-chain RPC}"
: "${PRIVATE_KEY:?set PRIVATE_KEY in env (never passed on command line)}"
EXPECTED_CHAIN_ID="${EXPECTED_CHAIN_ID:?set EXPECTED_CHAIN_ID}"
ACTUAL_CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
if [ "$ACTUAL_CHAIN_ID" != "$EXPECTED_CHAIN_ID" ]; then
  echo "ABORT: chain id $ACTUAL_CHAIN_ID != $EXPECTED_CHAIN_ID" >&2
  exit 1
fi
echo "DRY RUN / simulation only (no --broadcast). Set CONFIRM_BROADCAST=YES and use submit.sh to broadcast."
forge script script/Drain.s.sol:DrainScript --rpc-url "$RPC_URL" -vvvv
