#!/usr/bin/env bash
# EX-414 Step App uninitialized Lootbox implementation — guarded runner.
# Default is READ-ONLY dry-run simulation. Broadcast requires --broadcast,
# CONFIRM_BROADCAST=YES and PRIVATE_KEY in env (never printed/stored).
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"
for arg in "$@"; do
  case "$arg" in
    --dry-run) MODE="dry-run" ;;
    --broadcast) MODE="broadcast" ;;
    *) echo "unknown argument: $arg" >&2; exit 2 ;;
  esac
done

RPC="${AVAX_RPC_URL:-${AVAX_RPC:-https://avalanche-c-chain-rpc.publicnode.com}}"
CHAIN_ID="$(cast chain-id --rpc-url "$RPC")"
if [ "$CHAIN_ID" != "43114" ]; then
  echo "ABORT: RPC chain id is $CHAIN_ID, expected 43114 (Avalanche C-Chain)" >&2
  exit 2
fi

if [ "$MODE" = "broadcast" ]; then
  if [ "${CONFIRM_BROADCAST:-NO}" != "YES" ]; then
    echo "REFUSING: broadcast requires CONFIRM_BROADCAST=YES" >&2
    exit 2
  fi
  if [ -z "${PRIVATE_KEY:-}" ]; then
    echo "REFUSING: broadcast requires PRIVATE_KEY in env" >&2
    exit 2
  fi
  export CONFIRM_BROADCAST=YES
  exec forge script script/StepAppExploit.s.sol:StepAppExploit --rpc-url "$RPC" --broadcast -vvv
else
  export CONFIRM_BROADCAST=NO
  exec forge script script/StepAppExploit.s.sol:StepAppExploit --rpc-url "$RPC" -vvv
fi
