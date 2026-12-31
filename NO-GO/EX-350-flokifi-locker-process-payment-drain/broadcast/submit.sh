#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
: "${RPC_URL:?set RPC_URL to a BSC RPC endpoint (env only)}"
: "${PRIVATE_KEY:?set PRIVATE_KEY in env only; never commit/paste a key}"
if [ "${CONFIRM_BROADCAST:-NO}" != "YES_I_UNDERSTAND_EX350_NO_GO" ]; then
  echo "REFUSING TO BROADCAST: this is a NO-GO dust reproduction. Set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX350_NO_GO explicitly after reviewing dry-run output." >&2
  exit 2
fi
ACTUAL_CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
if [ "$ACTUAL_CHAIN_ID" != "56" ]; then
  echo "ABORT: chain id $ACTUAL_CHAIN_ID != 56 (BSC)" >&2
  exit 1
fi
# No canonical permissionless private mempool on BSC; direct submission to RPC_URL.
# Optional private route: point RPC_URL at an authenticated bloXroute BSC Protect / 48Club endpoint
# (credentials in env only) if available; otherwise treat the tx as public-mempool.
forge script script/EX350ProcessPayment.s.sol:EX350ProcessPayment --rpc-url "$RPC_URL" --broadcast -vvvv
