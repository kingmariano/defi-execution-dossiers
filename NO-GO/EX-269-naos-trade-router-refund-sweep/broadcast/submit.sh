#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
: "${RPC_URL:?set RPC_URL to a Base mainnet RPC endpoint}"
: "${PRIVATE_KEY:?set PRIVATE_KEY in env (never on CLI)}"
if [ "${CONFIRM_BROADCAST:-NO}" != "YES" ]; then
  echo "REFUSING TO BROADCAST: set CONFIRM_BROADCAST=YES explicitly after reviewing dry-run output." >&2
  exit 1
fi
CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
if [ "$CHAIN_ID" != "8453" ]; then echo "ABORT: wrong chain id $CHAIN_ID" >&2; exit 1; fi
# Base uses the Coinbase sequencer with no public P2P mempool; submit directly to the Base RPC/sequencer in RPC_URL.
forge script script/NaosSweep.s.sol:NaosSweepScript --rpc-url "$RPC_URL" --broadcast -vvvv
