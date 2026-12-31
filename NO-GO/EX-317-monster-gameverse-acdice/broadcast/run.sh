#!/usr/bin/env bash
# EX-317 Monster Gameverse guarded runner. Dry-run by default; never prints keys.
set -euo pipefail
cd "$(dirname "$0")"
MODE="${1:---dry-run}"
if [[ "${RPC_URL:-}" == "" ]]; then
  echo "ERROR: set RPC_URL to a Fantom Opera mainnet (chainId 250) RPC endpoint." >&2
  exit 1
fi
if [[ "$MODE" == "--broadcast" ]]; then
  if [[ "${CONFIRM_BROADCAST:-}" != "YES" ]]; then
    echo "REFUSING broadcast: export CONFIRM_BROADCAST=YES only after reviewing dry-run." >&2
    exit 2
  fi
  if [[ "${PRIVATE_KEY:-}" == "" ]]; then
    echo "REFUSING broadcast: PRIVATE_KEY not set in environment." >&2
    exit 2
  fi
  export PHASE="${PHASE:-summon}"
  echo "Foundry fixed-expect broadcast EX-317 phase=${PHASE}. For timing-correct per-block loop use attack_eoa.py." >&2
  forge script script/Ex317Attack.s.sol:Ex317Attack --rpc-url "$RPC_URL" --broadcast -vvvv
else
  if [[ "$MODE" != "--dry-run" ]]; then
    echo "Usage: ./run.sh [--dry-run|--broadcast]" >&2
    exit 64
  fi
  echo "Dry-run EX-317 (local Fantom fork, no transactions sent)." >&2
  forge script script/Ex317Attack.s.sol:Ex317Attack --rpc-url "$RPC_URL" --sender 0x000000000000000000000000000000000000bEEF -vvvv
fi
