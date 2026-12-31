#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
: "${RPC_URL:?set RPC_URL to the target-chain RPC}"
: "${PRIVATE_KEY:?set PRIVATE_KEY in env (never passed on command line)}"
EXPECTED_CHAIN_ID="${EXPECTED_CHAIN_ID:?set EXPECTED_CHAIN_ID}"
if [ "${CONFIRM_BROADCAST:-NO}" != "YES" ]; then
  echo "REFUSING TO BROADCAST: set CONFIRM_BROADCAST=YES explicitly after reviewing dry-run output." >&2
  exit 1
fi
ACTUAL_CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
if [ "$ACTUAL_CHAIN_ID" != "$EXPECTED_CHAIN_ID" ]; then
  echo "ABORT: chain id $ACTUAL_CHAIN_ID != $EXPECTED_CHAIN_ID" >&2
  exit 1
fi
# No private relay exists on this chain; transaction is submitted directly to the RPC endpoint in RPC_URL.
forge script script/Drain.s.sol:DrainScript --rpc-url "$RPC_URL" --broadcast -vvvv
