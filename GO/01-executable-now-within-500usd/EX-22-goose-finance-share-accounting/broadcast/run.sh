#!/usr/bin/env bash
# EX-22 guarded submission wrapper. Dry-run is the default; live broadcast requires explicit gates.
set -euo pipefail
cd "$(dirname "$0")"

MODE="${1:-dry-run}"
RPC_URL="${RPC_URL:-https://bsc-rpc.publicnode.com}"
export RPC_URL

CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
if [ "$CHAIN_ID" != "56" ]; then
  echo "ABORT: RPC chain id is $CHAIN_ID, expected 56 (BSC)" >&2
  exit 1
fi

if [ "$MODE" = "--broadcast" ] || [ "$MODE" = "broadcast" ]; then
  if [ "${CONFIRM_BROADCAST:-}" != "I_UNDERSTAND_EX-22_BSC" ]; then
    echo "ABORT: set CONFIRM_BROADCAST=I_UNDERSTAND_EX-22_BSC to enable broadcast" >&2
    exit 1
  fi
  if [ -z "${PRIVATE_KEY:-}" ]; then
    echo "ABORT: PRIVATE_KEY env var is required for broadcast" >&2
    exit 1
  fi
  SUBMIT_RPC_URL="${PRIVATE_RPC_URL:-$RPC_URL}"
  SUBMIT_CHAIN_ID="$(cast chain-id --rpc-url "$SUBMIT_RPC_URL")"
  if [ "$SUBMIT_CHAIN_ID" != "56" ]; then
    echo "ABORT: submit RPC chain id is $SUBMIT_CHAIN_ID, expected 56" >&2
    exit 1
  fi
  if [ -z "${PRIVATE_RPC_URL:-}" ]; then
    echo "WARNING: PRIVATE_RPC_URL not set; public mempool submission risks copycat/griefing. Recommended: https://bsc.rpc.blxrbdn.com or https://bscrpc.pancakeswap.finance" >&2
  fi
  echo "Broadcasting EX-22 deploy + atomic attack + BNB swap on BSC. Confirmation gate accepted."
  forge script src/GooseAttack.s.sol:GooseAttackScript --rpc-url "$SUBMIT_RPC_URL" --broadcast -vv
else
  if [ "$MODE" != "dry-run" ] && [ "$MODE" != "--dry-run" ]; then
    echo "Usage: RPC_URL=... [PRIVATE_RPC_URL=...] [PRIVATE_KEY=...] ./run.sh [dry-run|--broadcast]" >&2
    exit 2
  fi
  export PRIVATE_KEY="${PRIVATE_KEY:-0}"
  echo "DRY-RUN (default): simulating deployment + atomic attack on BSC state; NO transaction is broadcast."
  forge script src/GooseAttack.s.sol:GooseAttackScript --rpc-url "$RPC_URL" --sender "${SENDER:-0x000000000000000000000000000000000000dEaD}" -vv
fi
