#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
: "${RPC_URL:?set RPC_URL to a World Chain (chainId 480) HTTP RPC; never put key-bearing URLs in files}"
MODE="dry-run"
if [ "${1:-}" = "--broadcast" ]; then MODE="broadcast"; fi
if [ "$MODE" = "broadcast" ]; then
  if [ "${CONFIRM_BROADCAST:-}" != "YES" ]; then
    echo "REFUSING: set CONFIRM_BROADCAST=YES explicitly to broadcast (NO-GO economics)." >&2; exit 2
  fi
  : "${PRIVATE_KEY:?set PRIVATE_KEY in environment (never commit it)}"
  echo "BROADCAST MODE: EX-281 daily BOTR claim (NO-GO: ~$1.85e-6 reward vs ~$0.00030 gas+L1)."
  forge script script/ClaimDaily.s.sol:ClaimDaily --rpc-url "$RPC_URL" --broadcast -vvvv
else
  echo "DRY-RUN (no transactions sent). To broadcast: CONFIRM_BROADCAST=YES PRIVATE_KEY=... ./run.sh --broadcast"
  forge script script/ClaimDaily.s.sol:ClaimDaily --rpc-url "$RPC_URL" --skip-simulation -vv
fi
