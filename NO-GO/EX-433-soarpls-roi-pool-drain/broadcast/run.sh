#!/usr/bin/env bash
set -euo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$DIR"
MODE="${1:---dry-run}"
if [ -z "${RPC_URL:-}" ]; then echo "Set RPC_URL (PulseChain HTTP RPC; value not stored in files)" >&2; exit 2; fi
if [ "$MODE" = "--dry-run" ]; then
  STAGE="${STAGE:-preview}" forge script SoarPlsDrain.s.sol --rpc-url "$RPC_URL" -vv
  exit $?
fi
if [ "$MODE" = "--broadcast" ]; then
  if [ "${CONFIRM_BROADCAST:-NO}" != "YES" ]; then echo "Refusing broadcast: set CONFIRM_BROADCAST=YES explicitly" >&2; exit 3; fi
  if [ -z "${PRIVATE_KEY:-}" ]; then echo "Refusing broadcast: PRIVATE_KEY env missing" >&2; exit 3; fi
  if [ -z "${STAGE:-}" ] || [ "$STAGE" = "preview" ]; then echo "Refusing broadcast: set STAGE=seed|invest|withdraw" >&2; exit 3; fi
  # PulseChain has no Flashbots/MEV-Blocker private relay; submit to trusted RPC. If PRIVATE_RPC_URL is set it is used.
  RPC="${PRIVATE_RPC_URL:-$RPC_URL}"
  forge script SoarPlsDrain.s.sol --rpc-url "$RPC" --broadcast -vv
  exit $?
fi
echo "usage: ./run.sh [--dry-run|--broadcast]  (env: RPC_URL, STAGE, CONFIRM_BROADCAST, PRIVATE_KEY, PRIVATE_RPC_URL, INVEST_WEI, REFERRER)" >&2
exit 2
