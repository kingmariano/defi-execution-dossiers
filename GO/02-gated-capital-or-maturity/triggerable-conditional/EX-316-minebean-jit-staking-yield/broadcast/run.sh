#!/usr/bin/env bash
# EX-316 MineBean guarded runner. Dry-run by default; never prints keys.
set -euo pipefail
cd "$(dirname "$0")"

MODE="${1:---dry-run}"
PHASE="${PHASE:-full}"
if [[ "${RPC_URL:-}" == "" ]]; then
  echo "ERROR: set RPC_URL to a Base mainnet (chainId 8453) RPC endpoint." >&2
  exit 1
fi

if [[ "$MODE" == "--broadcast" ]]; then
  if [[ "${CONFIRM_BROADCAST:-}" != "YES" ]]; then
    echo "REFUSING broadcast: export CONFIRM_BROADCAST=YES only after reviewing the dry-run." >&2
    exit 2
  fi
  if [[ "${PRIVATE_KEY:-}" == "" ]]; then
    echo "REFUSING broadcast: PRIVATE_KEY is not set in the environment." >&2
    exit 2
  fi
  export PHASE
  echo "Broadcasting EX-316 phase=${PHASE} on Base (chainId 8453). Never share your key." >&2
  forge script script/Ex316Attack.s.sol:Ex316Attack --rpc-url "$RPC_URL" --broadcast -vvvv
else
  if [[ "$MODE" != "--dry-run" ]]; then
    echo "Usage: [PHASE=full|deploy] ./run.sh [--dry-run|--broadcast]" >&2
    exit 64
  fi
  export PHASE
  echo "Dry-run EX-316 phase=${PHASE} (local fork, no transactions sent)." >&2
  forge script script/Ex316Attack.s.sol:Ex316Attack --rpc-url "$RPC_URL" --sender 0x000000000000000000000000000000000000bEEF -vvvv
fi
