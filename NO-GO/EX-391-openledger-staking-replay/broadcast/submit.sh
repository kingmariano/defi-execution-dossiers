#!/usr/bin/env bash
# EX-391 conditional submission wrapper. Default: forge simulation only (no broadcast).
# Broadcast requires CONFIRM_BROADCAST=YES CONFIRM_RECIPIENT_CONTROL=YES, env PRIVATE_KEY, RECIPIENT equal signer.
set -euo pipefail
cd "$(dirname "$0")"
PHASE="${PHASE:-scan}"
BROADCAST=0
while [ $# -gt 0 ]; do
  case "$1" in
    --phase) PHASE="$2"; shift 2;;
    --broadcast) BROADCAST=1; shift;;
    *) echo "unknown arg $1" >&2; exit 2;;
  esac
done
export FOUNDRY_OUT="${FOUNDRY_OUT:-/tmp/ex391_out}"
export FOUNDRY_CACHE_PATH="${FOUNDRY_CACHE_PATH:-/tmp/ex391_cache}"
export FOUNDRY_BROADCAST="${FOUNDRY_BROADCAST:-/tmp/ex391_broadcast}"
RPC="${RPC_URL:-https://mainnet.gateway.tenderly.co}"

if [ "$BROADCAST" = "0" ]; then
  echo "[dry-run] Simulating PHASE=$PHASE (no --broadcast, no key required)"
  if [ "$PHASE" = "simulate" ]; then
    PHASE=simulate forge script script/Replay.s.sol:ReplayScript --rpc-url "$RPC" -vv
  else
    forge script script/Preflight.s.sol:Preflight --rpc-url "$RPC" -vv
  fi
  echo "SIMULATION COMPLETE (no tx broadcast)."
  exit 0
fi

: "${PRIVATE_KEY:?set PRIVATE_KEY in env only}"
[ "${CONFIRM_BROADCAST:-NO}" = "YES" ] || { echo "ABORT: set CONFIRM_BROADCAST=YES" >&2; exit 1; }
[ "${CONFIRM_RECIPIENT_CONTROL:-NO}" = "YES" ] || { echo "ABORT: set CONFIRM_RECIPIENT_CONTROL=YES (gate: only signed recipient can execute)" >&2; exit 1; }
[ "${PHASE}" = "replay" ] || { echo "ABORT: only PHASE=replay is broadcastable; scan/simulate are dry-run" >&2; exit 1; }
RPC_LIVE="${PRIVATE_RPC_URL:-$RPC}"
echo "LIVE BROADCAST PHASE=replay via private RPC (env key only). NO-GO gate requires recipient key."
read -r -p "Type BROADCAST to continue on Ethereum mainnet: " ok
[ "$ok" = "BROADCAST" ] || { echo "aborted"; exit 1; }
PHASE=replay forge script script/Replay.s.sol:ReplayScript --rpc-url "$RPC_LIVE" --broadcast --slow -vvv
