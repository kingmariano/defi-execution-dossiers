#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
MODE="dry-run"
for arg in "$@"; do
  case "$arg" in
    --dry-run) MODE="dry-run" ;;
    --broadcast) MODE="broadcast" ;;
    *) echo "usage: ./run.sh [--dry-run|--broadcast]" >&2; exit 2 ;;
  esac
done
if [ "$MODE" = "broadcast" ]; then
  exec ./submit.sh --broadcast
fi
: "${RPC_URL:?export RPC_URL to an Arbitrum One RPC endpoint (no key in file)}"
if [ -z "${PRIVATE_KEY:-}" ]; then
  echo "PRIVATE_KEY must be set in env for forge simulation (a dummy test key is fine for dry-run; never commit a key)" >&2
  exit 2
fi
export WORKER_SET="${WORKER_SET:-optimized}"
export INCLUDE_REBALANCE="${INCLUDE_REBALANCE:-0}"
echo "[dry-run] chain 42161, WORKER_SET=${WORKER_SET}, INCLUDE_REBALANCE=${INCLUDE_REBALANCE}; no transaction will be sent"
forge script OpenWorldReinvest.s.sol:OpenWorldReinvest --rpc-url "$RPC_URL" -vvvv
