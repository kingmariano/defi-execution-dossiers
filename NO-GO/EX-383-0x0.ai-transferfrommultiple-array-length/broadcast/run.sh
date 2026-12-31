#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
CHAIN="${CHAIN:-ethereum}"
if [[ "$CHAIN" == "ethereum" ]]; then
  EXPECTED_CHAIN=1
  DEFAULT_RPC="https://eth.drpc.org"
elif [[ "$CHAIN" == "bsc" ]]; then
  EXPECTED_CHAIN=56
  DEFAULT_RPC="https://bsc-rpc.publicnode.com"
else
  echo "ABORT: CHAIN must be ethereum or bsc" >&2; exit 2
fi
RPC="${RPC_URL:-$DEFAULT_RPC}"
ACTUAL_CHAIN="$(cast chain-id --rpc-url "$RPC")"
if [[ "$ACTUAL_CHAIN" != "$EXPECTED_CHAIN" ]]; then
  echo "ABORT: chain id is $ACTUAL_CHAIN, expected $EXPECTED_CHAIN for CHAIN=$CHAIN" >&2
  exit 2
fi
: "${ATTACKER:?set ATTACKER env to the address whose relayer/calldata you control}"
if [[ "${1:-}" == "--broadcast" ]]; then
  if [[ "${CONFIRM_BROADCAST:-}" != "YES_I_UNDERSTAND" ]]; then
    echo "ABORT: --broadcast requires CONFIRM_BROADCAST=YES_I_UNDERSTAND" >&2; exit 2
  fi
  if [[ -z "${PRIVATE_KEY:-}" ]]; then
    echo "ABORT: broadcast requires PRIVATE_KEY env (read inside forge script; never pass on CLI)" >&2; exit 2
  fi
  export BROADCAST_MODE=YES
  export EXPECTED_CHAIN_ID="$EXPECTED_CHAIN"
  FOUNDRY_OUT="${FOUNDRY_OUT:-/tmp/EX383-forge-out}" FOUNDRY_CACHE_PATH="${FOUNDRY_CACHE_PATH:-/tmp/EX383-forge-cache}" \
    forge script script/ArcaneDrain.s.sol:ArcaneDrainScript --rpc-url "$RPC" --broadcast -vvvv
else
  export BROADCAST_MODE=NO
  export EXPECTED_CHAIN_ID="$EXPECTED_CHAIN"
  FOUNDRY_OUT="${FOUNDRY_OUT:-/tmp/EX383-forge-out}" FOUNDRY_CACHE_PATH="${FOUNDRY_CACHE_PATH:-/tmp/EX383-forge-cache}" \
    forge script script/ArcaneDrain.s.sol:ArcaneDrainScript --rpc-url "$RPC" -vvvv
fi
