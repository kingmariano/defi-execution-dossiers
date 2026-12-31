#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

# EX-40 Salvor ArtMarketplace buyNFTs() msg.value reuse broadcast package.
# VERDICT IS NO-GO (expected net ~$0.28 before cross-chain bridge, < $5). Package is for
# verification/reproduction only; do not broadcast expecting profit.
# Read-only by default (dry-run simulation on a fork). Never prints secrets.
# Required env: RPC_URL
# For --broadcast only: PRIVATE_KEY, CONFIRM_BROADCAST=YES_BROADCAST_EX-40

EXPECTED_CHAIN_ID=43114
PIN_BLOCK=103755700
MODE="dry-run"
if [[ "${1:-}" == "--broadcast" ]]; then MODE="broadcast"; elif [[ "${1:-}" == "--dry-run" || -z "${1:-}" ]]; then MODE="dry-run"; else echo "usage: $0 [--dry-run|--broadcast]"; exit 2; fi

if [[ -z "${RPC_URL:-}" ]]; then
  echo "ABORT: RPC_URL is not set (Avalanche C-Chain RPC for dry-run)." >&2
  exit 1
fi

CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
if [[ "$CHAIN_ID" != "$EXPECTED_CHAIN_ID" ]]; then
  echo "ABORT: wrong chain id $CHAIN_ID (expected $EXPECTED_CHAIN_ID)" >&2
  exit 1
fi

if [[ "$MODE" == "dry-run" ]]; then
  echo "=== EX-40 DRY RUN (simulation only; no tx broadcast) chain=$CHAIN_ID pin=$PIN_BLOCK ==="
  echo "=== NOTE: verdict NO-GO (net ~0.28 USD before bridge); use for verification only ==="
  DRY_RUN=true forge script script/Exploit.s.sol:ExploitScript --fork-url "$RPC_URL" --fork-block-number "$PIN_BLOCK" -vvv
  echo "=== DRY RUN COMPLETE: no transaction was signed or broadcast ==="
else
  if [[ "${CONFIRM_BROADCAST:-}" != "YES_BROADCAST_EX-40" ]]; then
    echo "ABORT: set CONFIRM_BROADCAST=YES_BROADCAST_EX-40 to authorize broadcasting." >&2
    exit 1
  fi
  if [[ -z "${PRIVATE_KEY:-}" ]]; then
    echo "ABORT: PRIVATE_KEY env is required for --broadcast (never put it in a file)." >&2
    exit 1
  fi
  echo "=== EX-40 BROADCAST: chain=$CHAIN_ID (WARNING: NO-GO; value ~$0.28 before bridge fees) ==="
  DRY_RUN=false forge script script/Exploit.s.sol:ExploitScript --rpc-url "$RPC_URL" --broadcast -vvv
fi
