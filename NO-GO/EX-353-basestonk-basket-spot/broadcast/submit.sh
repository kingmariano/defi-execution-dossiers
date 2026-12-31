#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
: "${RPC_URL:?set RPC_URL to Base mainnet RPC (env name only)}"
: "${PRIVATE_KEY:?set PRIVATE_KEY in env (never passed on command line)}"
if [ "${CONFIRM_BROADCAST:-NO}" != "YES" ]; then
  echo "REFUSING TO BROADCAST: set CONFIRM_BROADCAST=YES explicitly after reviewing dry-run output." >&2
  exit 1
fi
EXPECTED_CHAIN_ID=8453
ACTUAL_CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
if [ "$ACTUAL_CHAIN_ID" != "$EXPECTED_CHAIN_ID" ]; then
  echo "ABORT: chain id $ACTUAL_CHAIN_ID != 8453" >&2
  exit 1
fi
./run.sh --broadcast
