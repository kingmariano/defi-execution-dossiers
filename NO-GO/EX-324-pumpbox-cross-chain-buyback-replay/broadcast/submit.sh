#!/usr/bin/env bash
# EX-324 guarded broadcaster. Refuses to run unless CONFIRM_BROADCAST=YES.
# Keys are read from the environment only and are never echoed.
set -euo pipefail
cd "$(dirname "$0")"

if [ "${CONFIRM_BROADCAST:-NO}" != "YES" ]; then
  echo "ABORT: broadcast disabled. Export CONFIRM_BROADCAST=YES to enable." >&2
  exit 1
fi
: "${PRIVATE_KEY:?set PRIVATE_KEY in the environment (never in a file)}"
: "${RH_RPC_URL:?set RH_RPC_URL to a Robinhood Chain (chainId 4663) RPC}"
: "${SELLER:?set SELLER to the authorizedSeller wallet address (must match key)}"

echo "Broadcasting guarded PumpBox buyback replay on Robinhood Chain (chainId 4663)."
echo "Preflight checks inside Replay.s.sol will abort before any transaction if token ownership, nonce, expiry or fund checks fail."
forge script script/Replay.s.sol --rpc-url "${RH_RPC_URL}" --broadcast -vv

echo "Broadcast submitted. Verify on https://robinhoodchain.blockscout.com/address/0x641c14BB5DeBE0a5e22546f48292c388e42459db"
