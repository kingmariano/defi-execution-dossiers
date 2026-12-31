#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
: "${RPC_URL:?set RPC_URL (Robinhood Chain RPC; never put a key-bearing URL in files)}"
MODE="dry-run"
if [ "${1:-}" = "--broadcast" ]; then MODE="broadcast"; fi
if [ "$MODE" = "broadcast" ]; then
  if [ "${CONFIRM_BROADCAST:-}" != "YES" ]; then
    echo "REFUSING: set CONFIRM_BROADCAST=YES explicitly to broadcast (NO-GO; victim required)." >&2
    exit 2
  fi
  : "${PRIVATE_KEY:?set PRIVATE_KEY in environment (never commit it)}"
  echo "BROADCAST MODE: PixelDeed owner action (NO-GO unless a victim already paid a rental)."
  CONFIRM_BROADCAST=YES forge script script/PixelDeedRentalBurn.s.sol:PixelDeedRentalBurn --rpc-url "$RPC_URL" --broadcast -vvvv
else
  echo "DRY-RUN (no transactions sent). Requires only a read RPC; dummy key 1 is used."
  forge script script/PixelDeedRentalBurn.s.sol:PixelDeedRentalBurn --rpc-url "$RPC_URL" -vvvv
fi
