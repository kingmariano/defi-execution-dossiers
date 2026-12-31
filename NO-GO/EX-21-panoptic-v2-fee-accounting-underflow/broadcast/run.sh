#!/usr/bin/env bash
# EX-21 guarded wrapper (NO-GO). Dry-run is the default; the preflight guard aborts before startBroadcast().
set -euo pipefail
cd "$(dirname "$0")"

MODE="${1:-dry-run}"
RPC_URL="${RPC_URL:-https://ethereum-rpc.publicnode.com}"
export RPC_URL

CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
if [ "$CHAIN_ID" != "1" ]; then
  echo "ABORT: RPC chain id is $CHAIN_ID, expected 1 (Ethereum mainnet)" >&2
  exit 1
fi

if [ "$MODE" = "--broadcast" ] || [ "$MODE" = "broadcast" ]; then
  if [ "${CONFIRM_BROADCAST:-}" != "I_UNDERSTAND_EX-21_NO_GO" ]; then
    echo "ABORT: set CONFIRM_BROADCAST=I_UNDERSTAND_EX-21_NO_GO only if you still want the guarded preflight (it will still abort on live state)" >&2
    exit 1
  fi
  if [ -z "${PRIVATE_KEY:-}" ]; then
    echo "ABORT: PRIVATE_KEY env var is required (guard still aborts before startBroadcast on live state)" >&2
    exit 1
  fi
  SUBMIT_RPC_URL="${PRIVATE_RPC_URL:-$RPC_URL}"
  SUBMIT_CHAIN_ID="$(cast chain-id --rpc-url "$SUBMIT_RPC_URL")"
  if [ "$SUBMIT_CHAIN_ID" != "1" ]; then
    echo "ABORT: submit RPC chain id is $SUBMIT_CHAIN_ID, expected 1" >&2
    exit 1
  fi
  echo "EX-21 NO-GO: running guarded preflight; it must revert before startBroadcast() on live state."
  set +e
  forge script src/PanopticGuard.s.sol:PanopticGuardScript --rpc-url "$SUBMIT_RPC_URL" --broadcast -vv
  rc=$?
  set -e
  if [ "$rc" -ne 0 ]; then
    echo "ABORTED as expected (NO-GO): no transaction was broadcast." >&2
    exit 1
  fi
else
  if [ "$MODE" != "dry-run" ] && [ "$MODE" != "--dry-run" ]; then
    echo "Usage: RPC_URL=... [PRIVATE_RPC_URL=...] ./run.sh [dry-run|--broadcast]" >&2
    exit 2
  fi
  export PRIVATE_KEY="${PRIVATE_KEY:-0}"
  echo "DRY-RUN (default): EX-21 NO-GO preflight; expected to abort before any broadcast."
  set +e
  forge script src/PanopticGuard.s.sol:PanopticGuardScript --rpc-url "$RPC_URL" --sender "${SENDER:-0x000000000000000000000000000000000000dEaD}" -vv
  rc=$?
  set -e
  if [ "$rc" -ne 0 ]; then
    echo "Preflight aborted (expected NO-GO): pool guardian-locked / sender owns no position. No transaction broadcast." >&2
    exit 1
  fi
fi
