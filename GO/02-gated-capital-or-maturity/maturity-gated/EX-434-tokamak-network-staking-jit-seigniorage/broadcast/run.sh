#!/usr/bin/env bash
set -euo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$DIR"
MODE="${1:---dry-run}"
if [ -z "${RPC_URL:-}" ]; then echo "Set RPC_URL (Ethereum mainnet HTTP RPC; value not stored in files)" >&2; exit 2; fi
if [ "$MODE" = "--dry-run" ]; then
  STAGE="${STAGE:-preview}" forge script TokamakJit.s.sol:TokamakJit --rpc-url "$RPC_URL" -vv
  exit $?
fi
if [ "$MODE" = "--broadcast" ]; then
  if [ "${CONFIRM_BROADCAST:-NO}" != "YES" ]; then echo "Refusing broadcast: set CONFIRM_BROADCAST=YES explicitly" >&2; exit 3; fi
  if [ -z "${PRIVATE_KEY:-}" ]; then echo "Refusing broadcast: PRIVATE_KEY env missing" >&2; exit 3; fi
  if [ -z "${STAGE:-}" ] || [ "${STAGE}" = "preview" ]; then echo "Refusing broadcast: set STAGE=deploy|attack|claim" >&2; exit 3; fi
  # Private mempool: put Flashbots Protect REDACTED or MEV Blocker https://rpc.mevblocker.io in PRIVATE_RPC_URL.
  RPC="${PRIVATE_RPC_URL:-$RPC_URL}"
  forge script TokamakJit.s.sol:TokamakJit --rpc-url "$RPC" --broadcast -vv
  exit $?
fi
echo "usage: ./run.sh [--dry-run|--broadcast]  (env: RPC_URL, PRIVATE_RPC_URL, STAGE, CONFIRM_BROADCAST, PRIVATE_KEY, LAYER2, TON_AMOUNT_WEI, HELPER)" >&2
exit 2
