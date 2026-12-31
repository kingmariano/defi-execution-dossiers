#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

: "${RPC_URL:?set RPC_URL to a Base mainnet RPC endpoint}"
CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
if [ "$CHAIN_ID" != "8453" ]; then
  echo "ABORT: chain id $CHAIN_ID != 8453 (Base)" >&2
  exit 1
fi
SENDER="${SENDER:-0x21e99B325d53FE3d574ac948B9CB1519DA03E518}"
ROUTER=0xaA1ABCaa41c51F38f91A5cfF69a35c00EA0FE531
echo "chain_id=$CHAIN_ID sender=$SENDER router=$ROUTER"
CODE="$(cast code "$ROUTER" --rpc-url "$RPC_URL")"
HASH="$(cast keccak "$CODE")"
EXPECT=0xb3e86907ecc11028535bcd09f3b6e8cfc91421a550b2b36ce4cf70e8f11fb6a9
if [ "${HASH,,}" != "${EXPECT,,}" ]; then
  echo "ABORT: router codehash mismatch got $HASH expected $EXPECT" >&2
  exit 1
fi
BAL="$(cast balance "$ROUTER" --rpc-url "$RPC_URL")"
echo "router_balance_wei=$BAL"
if [ "$BAL" -eq 0 ]; then
  echo "ABORT: router native balance is zero (already swept or withdrawn)" >&2
  exit 1
fi

if [ "${CONFIRM_BROADCAST:-NO}" = "YES" ]; then
  : "${PRIVATE_KEY:?set PRIVATE_KEY in env for broadcast (never on CLI)}"
  echo "BROADCAST ARMED: submitting 1 transaction to $RPC_URL (chain $CHAIN_ID)"
  forge script script/NaosSweep.s.sol:NaosSweepScript --rpc-url "$RPC_URL" --broadcast -vvvv
else
  echo "DRY-RUN: simulating only (no --broadcast). Set CONFIRM_BROADCAST=YES and PRIVATE_KEY to broadcast."
  forge script script/NaosSweep.s.sol:NaosSweepScript --rpc-url "$RPC_URL" --sender "$SENDER" -vvvv
fi
