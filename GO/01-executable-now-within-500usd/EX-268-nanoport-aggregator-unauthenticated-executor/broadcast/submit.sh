#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
: "${RPC_URL:?set RPC_URL to a Base or Arbitrum RPC endpoint}"
: "${PRIVATE_KEY:?set PRIVATE_KEY in env (never on CLI)}"
if [ "${CONFIRM_BROADCAST:-NO}" != "YES" ]; then
  echo "REFUSING TO BROADCAST: set CONFIRM_BROADCAST=YES explicitly after reviewing dry-run output." >&2
  exit 1
fi
CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
case "$CHAIN_ID" in 8453|42161) ;; *) echo "ABORT: wrong chain id $CHAIN_ID" >&2; exit 1;; esac
# Base/Arbitrum have centralized sequencer ordering with no public P2P mempool; this submits directly to the sequencer RPC in RPC_URL.
forge script script/Drain.s.sol:DrainScript --rpc-url "$RPC_URL" --broadcast --slow -vvvv
