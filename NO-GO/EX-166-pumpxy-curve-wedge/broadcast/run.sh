#!/usr/bin/env bash
# PumpXY v1 wedge harness launcher (EX-166, Zircuit chain id 48900).
# Default mode is DRY-RUN: fork simulation only, no key, no broadcast.
# Real broadcast requires CONFIRM_BROADCAST=YES, ACTION=arm|exit, RPC_URL and
# PRIVATE_KEY in the environment. Never pass or print key values.
set -euo pipefail
cd "$(dirname "$0")"
MODE="${1:---dry-run}"
RPC_URL="${RPC_URL:-https://mainnet.zircuit.com}"
export RPC_URL
BLOCK="${PIN_BLOCK:-39102854}"

if [[ "$MODE" == "--dry-run" ]]; then
  exec forge script script/PumpXYWedge.s.sol:PumpXYWedge \
    --sig "simulate()" --rpc-url "$RPC_URL" --fork-block-number "$BLOCK" -vv
fi

if [[ "$MODE" == "--broadcast" ]]; then
  if [[ "${CONFIRM_BROADCAST:-NO}" != "YES" ]]; then
    echo "REFUSED: --broadcast requires explicit CONFIRM_BROADCAST=YES" >&2
    exit 1
  fi
  if [[ -z "${PRIVATE_KEY:-}" ]]; then
    echo "REFUSED: PRIVATE_KEY env var is required (never stored in files)" >&2
    exit 1
  fi
  if [[ "${ACTION:-}" != "arm" && "${ACTION:-}" != "exit" ]]; then
    echo "REFUSED: set ACTION=arm or ACTION=exit" >&2
    exit 1
  fi
  export ACTION
  exec forge script script/PumpXYWedge.s.sol:PumpXYWedge \
    --sig "run()" --rpc-url "$RPC_URL" --fork-block-number "$BLOCK" \
    --broadcast -vv
fi

echo "usage: $0 [--dry-run|--broadcast]" >&2
exit 2
