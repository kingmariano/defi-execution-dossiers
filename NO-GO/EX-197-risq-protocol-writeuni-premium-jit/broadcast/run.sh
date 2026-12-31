#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

ACTION="${ACTION:-enter}"
export ACTION
export UNI_AMOUNT="${UNI_AMOUNT:-1000000000000000000}"
MODE="${1:---dry-run}"

if [[ "$MODE" == "--broadcast" || "$MODE" == "--submit" ]]; then
  if [[ "${CONFIRM_BROADCAST:-}" != "YES" ]]; then
    echo "REFUSING TO BROADCAST: set CONFIRM_BROADCAST=YES explicitly." >&2
    exit 2
  fi
  if [[ -z "${PRIVATE_KEY:-}" ]]; then echo "REFUSING: PRIVATE_KEY env missing." >&2; exit 2; fi
  if [[ -z "${RPC_URL:-}" && -z "${PRIVATE_RPC_URL:-}" ]]; then echo "REFUSING: RPC_URL/PRIVATE_RPC_URL env missing." >&2; exit 2; fi
  echo "BROADCASTING ACTION=$ACTION UNI_AMOUNT=$UNI_AMOUNT (DO NOT PRINT KEY)"
  BROADCAST_RPC="${PRIVATE_RPC_URL:-$RPC_URL}"
  forge script src/RisqJitBroadcast.s.sol:RisqJitBroadcast --rpc-url "$BROADCAST_RPC" --broadcast -vvv
else
  echo "DRY-RUN (no broadcast): ACTION=$ACTION UNI_AMOUNT=$UNI_AMOUNT"
  RPC_SIM="${RPC_URL:-https://bsc-dataseed.binance.org}"
  unset PRIVATE_KEY || true
  ATTACKER="${ATTACKER:-0x000000000000000000000000000000000000bEEF}" \
    forge script src/RisqJitBroadcast.s.sol:RisqJitBroadcast --rpc-url "$RPC_SIM" -vvv
fi
