#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if [ "${1:-}" != "--broadcast" ]; then
  echo "Refusing: usage ./submit.sh --broadcast" >&2
  exit 2
fi
if [ "${CONFIRM_BROADCAST:-}" != "YES" ]; then
  echo "Refusing to broadcast: set CONFIRM_BROADCAST=YES only after reading REPORT.md (NO-GO while expected net < $5)" >&2
  exit 1
fi
: "${PRIVATE_KEY:?set PRIVATE_KEY in env only}"
: "${PRIVATE_RPC_URL:?set PRIVATE_RPC_URL (direct Arbitrum sequencer RPC; no verified private mempool relay)}"
export WORKER_SET="${WORKER_SET:-optimized}"
export INCLUDE_REBALANCE="${INCLUDE_REBALANCE:-0}"
echo "[broadcast] CONFIRM_BROADCAST=YES acknowledged; broadcasting WORKER_SET=${WORKER_SET}"
forge script OpenWorldReinvest.s.sol:OpenWorldReinvest --rpc-url "$PRIVATE_RPC_URL" --broadcast -vvvv
