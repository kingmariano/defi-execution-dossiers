#!/usr/bin/env bash
# Dry-run by default: simulates the sweep locally against live chain state, never signs or broadcasts.
set -euo pipefail
CHAIN="${1:-}"
if [[ "$CHAIN" != "taiko" && "$CHAIN" != "mantle" ]]; then
  echo "usage: ./run.sh taiko|mantle"; exit 2
fi
if [[ "$CHAIN" == "taiko" ]]; then
  RPC_URL_DEFAULT="https://taiko-rpc.publicnode.com"; CHAIN_ID=167000; RPC_ENV=TAIKO_RPC_URL
else
  RPC_URL_DEFAULT="https://rpc.mantle.xyz"; CHAIN_ID=5000; RPC_ENV=MANTLE_RPC_URL
fi
RPC="${!RPC_ENV:-$RPC_URL_DEFAULT}"
export BROADCAST=0
cd "$(dirname "$0")"
forge script Sweep.s.sol:Sweep --rpc-url "$RPC" --chain "$CHAIN_ID" -vv
