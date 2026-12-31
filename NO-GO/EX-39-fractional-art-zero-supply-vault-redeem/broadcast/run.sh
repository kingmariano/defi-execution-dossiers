#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

# EX-39 Fractional Art zero-supply Vault.redeem() broadcast package.
# Read-only by default (dry-run simulation on a fork). Never prints secrets.
# Required env: RPC_URL
# For --broadcast only: PRIVATE_KEY, CONFIRM_BROADCAST=YES_BROADCAST_EX-39
# Optional: SIM_SENDER unused by default; RPC_URL can be Flashbots Protect/MEV Blocker for private submission.

EXPECTED_CHAIN_ID=1
PIN_BLOCK=26682390
MODE="dry-run"
if [[ "${1:-}" == "--broadcast" ]]; then MODE="broadcast"; elif [[ "${1:-}" == "--dry-run" || -z "${1:-}" ]]; then MODE="dry-run"; else echo "usage: $0 [--dry-run|--broadcast]"; exit 2; fi

if [[ -z "${RPC_URL:-}" ]]; then
  echo "ABORT: RPC_URL is not set (use a keyless RPC for dry-run; use Flashbots Protect/MEV Blocker for private broadcast)." >&2
  exit 1
fi

CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
if [[ "$CHAIN_ID" != "$EXPECTED_CHAIN_ID" ]]; then
  echo "ABORT: wrong chain id $CHAIN_ID (expected $EXPECTED_CHAIN_ID)" >&2
  exit 1
fi

if [[ "$MODE" == "dry-run" ]]; then
  echo "=== EX-39 DRY RUN (simulation only; no tx broadcast) chain=$CHAIN_ID pin=$PIN_BLOCK ==="
  echo "=== preflight: vault state/supply/basket/5 items checked inside script and constructor ==="
  DRY_RUN=true forge script script/Redeem.s.sol:RedeemScript --fork-url "$RPC_URL" --fork-block-number "$PIN_BLOCK" -vvv
  echo "=== DRY RUN COMPLETE: no transaction was signed or broadcast ==="
else
  if [[ "${CONFIRM_BROADCAST:-}" != "YES_BROADCAST_EX-39" ]]; then
    echo "ABORT: set CONFIRM_BROADCAST=YES_BROADCAST_EX-39 to authorize broadcasting." >&2
    exit 1
  fi
  if [[ -z "${PRIVATE_KEY:-}" ]]; then
    echo "ABORT: PRIVATE_KEY env is required for --broadcast (never put it in a file)." >&2
    exit 1
  fi
  echo "=== EX-39 BROADCAST: chain=$CHAIN_ID (private RPC recommended: REDACTED or https://rpc.mevblocker.io) ==="
  DRY_RUN=false forge script script/Redeem.s.sol:RedeemScript --rpc-url "$RPC_URL" --broadcast -vvv
fi
