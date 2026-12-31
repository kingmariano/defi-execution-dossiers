#!/usr/bin/env bash
# Explicit broadcast wrapper. Requires CONFIRM_BROADCAST=YES and PRIVATE_KEY in env.
# Keys are read from env only and never printed. RPC URL must be supplied via env.
set -euo pipefail
CHAIN="${1:-}"
if [[ "$CHAIN" != "taiko" && "$CHAIN" != "mantle" ]]; then
  echo "usage: CONFIRM_BROADCAST=YES PRIVATE_KEY=... TAIKO_RPC_URL|MANTLE_RPC_URL=... ./submit.sh taiko|mantle"; exit 2
fi
if [[ "${CONFIRM_BROADCAST:-}" != "YES" ]]; then
  echo "ABORT: set CONFIRM_BROADCAST=YES to broadcast"; exit 3
fi
if [[ -z "${PRIVATE_KEY:-}" ]]; then
  echo "ABORT: PRIVATE_KEY env is required for broadcast"; exit 3
fi
if [[ "$CHAIN" == "taiko" ]]; then
  CHAIN_ID=167000; RPC="${TAIKO_RPC_URL:-}"; [[ -n "$RPC" ]] || { echo "ABORT: set TAIKO_RPC_URL (private endpoint preferred)"; exit 3; }
else
  CHAIN_ID=5000; RPC="${MANTLE_RPC_URL:-}"; [[ -n "$RPC" ]] || { echo "ABORT: set MANTLE_RPC_URL (private endpoint preferred)"; exit 3; }
fi
export BROADCAST=1
cd "$(dirname "$0")"
forge script Sweep.s.sol:Sweep --rpc-url "$RPC" --chain "$CHAIN_ID" --broadcast -vv
