#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
: "${RPC_URL:?set RPC_URL (Polygon or Base RPC endpoint; never put a key-bearing URL in files)}"
MODE="dry-run"
if [ "${1:-}" = "--broadcast" ]; then MODE="broadcast"; fi
if [ "$MODE" = "broadcast" ]; then
  if [ "${CONFIRM_BROADCAST:-}" != "YES" ]; then
    echo "REFUSING: set CONFIRM_BROADCAST=YES explicitly to broadcast (NO-GO analysis; not recommended)." >&2
    exit 2
  fi
  : "${PRIVATE_KEY:?set PRIVATE_KEY in environment (never commit it)}"
  echo "BROADCAST MODE: Polygon/Base srcDust sweep. Pre-flight passed only if forge simulation succeeds first."
  CONFIRM_BROADCAST=YES forge script script/GuaveSweep.s.sol:GuaveSweep --rpc-url "$RPC_URL" --broadcast -vvvv
else
  echo "DRY-RUN (no transactions sent). For actual broadcast (not recommended): CONFIRM_BROADCAST=YES PRIVATE_KEY=... RPC_URL=... ./run.sh --broadcast"
  forge script script/GuaveSweep.s.sol:GuaveSweep --rpc-url "$RPC_URL" --skip-simulation -vvvv
fi
