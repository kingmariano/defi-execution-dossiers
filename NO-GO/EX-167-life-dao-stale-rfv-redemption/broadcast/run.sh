#!/usr/bin/env bash
# Life DAO stale-RFV redemption harness (EX-167, Avalanche C-Chain id 43114).
# Default mode is DRY-RUN: fork simulation only, no key, no broadcast.
# Real broadcast requires CONFIRM_BROADCAST=YES, PRIVATE_KEY and RPC_URL in env.
set -euo pipefail
cd "$(dirname "$0")"
MODE="${1:---dry-run}"
RPC_URL="${RPC_URL:-https://avalanche-c-chain-rpc.publicnode.com}"
export RPC_URL
BLOCK="${PIN_BLOCK:-103874586}"

if [[ "$MODE" == "--dry-run" ]]; then
  exec forge script script/LifeDaoDrain.s.sol:LifeDaoDrain \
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
  exec forge script script/LifeDaoDrain.s.sol:LifeDaoDrain \
    --sig "run()" --rpc-url "$RPC_URL" --fork-block-number "$BLOCK" \
    --broadcast -vv
fi

echo "usage: $0 [--dry-run|--broadcast]" >&2
exit 2
