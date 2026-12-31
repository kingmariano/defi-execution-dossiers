#!/usr/bin/env bash
# EX-390 Arbius emission farm - phased submission wrapper.
# Default (no --broadcast): forge script simulation on a fork; no tx signed/broadcast.
# Broadcast requires explicit CONFIRM_BROADCAST=YES CONFIRM_ARBITRUM=YES, env PRIVATE_KEY and FARMER (except deploy).
set -euo pipefail
cd "$(dirname "$0")"
PHASE="${PHASE:-status}"
BROADCAST=0
while [ $# -gt 0 ]; do
  case "$1" in
    --phase) PHASE="$2"; shift 2;;
    --broadcast) BROADCAST=1; shift;;
    *) echo "unknown arg $1" >&2; exit 2;;
  esac
done
export FOUNDRY_OUT="${FOUNDRY_OUT:-/tmp/ex390_out}"
export FOUNDRY_CACHE_PATH="${FOUNDRY_CACHE_PATH:-/tmp/ex390_cache}"
export FOUNDRY_BROADCAST="${FOUNDRY_BROADCAST:-/tmp/ex390_broadcast}"
RPC="${RPC_URL:-https://arb1.arbitrum.io/rpc}"

if [ "$BROADCAST" = "0" ]; then
  echo "[dry-run] Simulating PHASE=$PHASE on fork via $RPC (no --broadcast, no key required)"
  PHASE="$PHASE" PRIVATE_KEY="${PRIVATE_KEY:-}" forge script script/Farmer.s.sol:FarmerScript --rpc-url "$RPC" -vv
  echo "SIMULATION COMPLETE (no tx broadcast)."
  exit 0
fi

: "${PRIVATE_KEY:?set PRIVATE_KEY in env only (never commit/print)}"
[ "${CONFIRM_BROADCAST:-NO}" = "YES" ] || { echo "ABORT: set CONFIRM_BROADCAST=YES" >&2; exit 1; }
[ "${CONFIRM_ARBITRUM:-NO}" = "YES" ] || { echo "ABORT: set CONFIRM_ARBITRUM=YES" >&2; exit 1; }
RPC_LIVE="${PRIVATE_RPC_URL:-$RPC}"
CHAIN=$(cast chain-id --rpc-url "$RPC_LIVE")
[ "$CHAIN" = "42161" ] || { echo "ABORT: chain id $CHAIN != 42161" >&2; exit 1; }
if [ "$PHASE" != "deploy" ]; then : "${FARMER:?set FARMER address from deploy phase}"; fi
echo "LIVE BROADCAST PHASE=$PHASE via $RPC_LIVE (env key only)."
read -r -p "Type BROADCAST to continue on Arbitrum One: " ok
[ "$ok" = "BROADCAST" ] || { echo "aborted"; exit 1; }
if [ "$PHASE" = "solve-all" ]; then
  CHUNK_SIZE="${CHUNK_SIZE:-50}"; TOTAL_TASKS="${TOTAL_TASKS:-1700}"
  TOTAL_CHUNKS=$(( (TOTAL_TASKS + CHUNK_SIZE - 1) / CHUNK_SIZE ))
  SPACING="${SOLVE_SPACING:-55}"
  echo "solve-all: $TOTAL_CHUNKS chunks of $CHUNK_SIZE, spacing ${SPACING}s (engine solutionRateLimit=1s/solution)"
  for i in $(seq 0 $((TOTAL_CHUNKS-1)) ); do
    echo "== solve chunk $i =="
    PHASE=solve CHUNK_START="$i" CHUNK_END=$((i+1)) forge script script/Farmer.s.sol:FarmerScript --rpc-url "$RPC_LIVE" --broadcast --slow -vvv
    if [ "$i" -lt $((TOTAL_CHUNKS-1)) ]; then sleep "$SPACING"; fi
  done
  exit 0
fi
PHASE="$PHASE" forge script script/Farmer.s.sol:FarmerScript --rpc-url "$RPC_LIVE" --broadcast --slow -vvv
