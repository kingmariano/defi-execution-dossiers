#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
RPC="${RPC_URL:-${ARBITRUM_RPC_URL:-https://arb1.arbitrum.io/rpc}}"
CHAIN="$(cast chain-id --rpc-url "$RPC")"
if [[ "$CHAIN" != "42161" ]]; then
  echo "ABORT: chain id is $CHAIN, expected 42161 (Arbitrum One)" >&2
  exit 2
fi
: "${ATTACKER:?set ATTACKER env to the address whose leaf/proof you hold}"
: "${AMOUNT_WEI:?set AMOUNT_WEI env (token raw units, 18 decimals)}"
: "${EPOCH:?set EPOCH env (historical nonzero snapshot epoch <= currentEpoch)}"
if [[ "${1:-}" == "--broadcast" ]]; then
  if [[ "${CONFIRM_BROADCAST:-}" != "YES_I_UNDERSTAND" ]]; then
    echo "ABORT: --broadcast requires CONFIRM_BROADCAST=YES_I_UNDERSTAND" >&2; exit 2
  fi
  if [[ -z "${PRIVATE_KEY:-}" ]]; then
    echo "ABORT: broadcast requires PRIVATE_KEY env (read inside forge script; never pass on CLI)" >&2; exit 2
  fi
  export BROADCAST_MODE=YES
  FOUNDRY_OUT="${FOUNDRY_OUT:-/tmp/EX311-forge-out}" FOUNDRY_CACHE_PATH="${FOUNDRY_CACHE_PATH:-/tmp/EX311-forge-cache}" \
    forge script script/EmergencyWithdraw.s.sol:EmergencyWithdrawScript --rpc-url "$RPC" --broadcast -vvvv
else
  export BROADCAST_MODE=NO
  FOUNDRY_OUT="${FOUNDRY_OUT:-/tmp/EX311-forge-out}" FOUNDRY_CACHE_PATH="${FOUNDRY_CACHE_PATH:-/tmp/EX311-forge-cache}" \
    forge script script/EmergencyWithdraw.s.sol:EmergencyWithdrawScript --rpc-url "$RPC" -vvvv
fi
