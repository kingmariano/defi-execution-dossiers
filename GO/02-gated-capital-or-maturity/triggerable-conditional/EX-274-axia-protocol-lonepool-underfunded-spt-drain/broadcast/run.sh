#!/usr/bin/env bash
# EX-274 Axia Protocol Polygon residual LonePool drain. Dry-run by default; never prints keys.
set -euo pipefail
cd "$(dirname "$0")"

PHASE="${PHASE:-simulate}"
MODE="${1:---dry-run}"

if [[ -z "${RPC_URL:-}" ]]; then
  echo "ERROR: set RPC_URL to a Polygon mainnet (chainId 137) RPC endpoint." >&2
  exit 1
fi

if [[ "$MODE" == "--broadcast" ]]; then
  if [[ "${CONFIRM_BROADCAST:-}" != "YES" ]]; then
    echo "REFUSING broadcast: export CONFIRM_BROADCAST=YES only after reviewing the dry-run and funded wallet." >&2
    exit 2
  fi
  if [[ -z "${PRIVATE_KEY:-}" ]]; then
    echo "REFUSING broadcast: PRIVATE_KEY is not set in the environment." >&2
    exit 2
  fi
  if [[ "$PHASE" != "stake" && "$PHASE" != "claim" ]]; then
    echo "REFUSING broadcast: PHASE must be stake or claim (simulate is dry-run only)." >&2
    exit 2
  fi
  echo "Broadcasting EX-274 PHASE=${PHASE} on Polygon chainId 137. Ensure the sender holds bridged WETH and POL gas." >&2
  forge script script/AxiaResidualDrain.s.sol:AxiaResidualDrain --rpc-url "$RPC_URL" --broadcast -vvvv
else
  if [[ "$MODE" != "--dry-run" ]]; then
    echo "Usage: PHASE=simulate|stake|claim ./run.sh [--dry-run|--broadcast]" >&2
    exit 64
  fi
  echo "Dry-run EX-274 PHASE=${PHASE} on Polygon fork (no transactions sent)." >&2
  forge script script/AxiaResidualDrain.s.sol:AxiaResidualDrain --rpc-url "$RPC_URL" --sender 0x000000000000000000000000000000000000bEEF -vvvv
fi
