#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
: "${RPC_URL:?set RPC_URL to a PulseChain (chainId 369) HTTP RPC; never put key-bearing URLs in files}"
MODE="dry-run"
if [ "${1:-}" = "--broadcast" ]; then MODE="broadcast"; fi
if [ "$MODE" = "broadcast" ]; then
  if [ "${CONFIRM_BROADCAST:-}" != "YES" ]; then
    echo "REFUSING: set CONFIRM_BROADCAST=YES explicitly to broadcast." >&2; exit 2
  fi
  : "${PRIVATE_KEY:?set PRIVATE_KEY in environment (never commit it)}"
  echo "BROADCAST MODE: EmitZap stranded-balance sweep on PulseChain (chainId 369)."
  forge script script/Sweep.s.sol:Sweep --rpc-url "$RPC_URL" --broadcast -vvvv
else
  echo "DRY-RUN (no transactions sent). To broadcast: CONFIRM_BROADCAST=YES PRIVATE_KEY=... ./run.sh --broadcast"
  forge script script/Sweep.s.sol:Sweep --rpc-url "$RPC_URL" --skip-simulation -vv
fi
