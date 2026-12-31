#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
: "${RPC_URL:?set RPC_URL (Base RPC endpoint; never put a key-bearing URL in files)}"
MODE="dry-run"
if [ "${1:-}" = "--broadcast" ]; then MODE="broadcast"; fi
if [ "$MODE" = "broadcast" ]; then
  if [ "${CONFIRM_BROADCAST:-}" != "YES" ]; then
    echo "REFUSING: set CONFIRM_BROADCAST=YES explicitly to broadcast." >&2
    exit 2
  fi
  : "${PRIVATE_KEY:?set PRIVATE_KEY in environment (never commit it)}"
  echo "BROADCAST MODE: EX-323 legacy PizzaTreasury drain. Preflight is enforced in script."
  CONFIRM_BROADCAST=YES forge script script/PizzaDrain.s.sol:PizzaDrain --rpc-url "$RPC_URL" --broadcast -vvvv
else
  echo "DRY-RUN (no transactions sent). Uses dummy key 1; no PRIVATE_KEY needed."
  forge script script/PizzaDrain.s.sol:PizzaDrain --rpc-url "$RPC_URL" -vvvv
fi
