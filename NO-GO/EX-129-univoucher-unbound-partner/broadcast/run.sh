#!/usr/bin/env bash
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
RPC="${BASE_RPC_URL:-${RPC_URL:-https://mainnet.base.org}}"
CHAIN_ID="$(cast chain-id --rpc-url "$RPC")"
if [ "$CHAIN_ID" != "8453" ]; then
  echo "ABORT: RPC chain id is $CHAIN_ID, expected 8453" >&2
  exit 2
fi
if [ -z "${VICTIM_CARD_ID:-}" ] || [ -z "${VICTIM_TO:-}" ] || [ -z "${VICTIM_SIG:-}" ]; then
  echo "NO-GO preflight: no victim-signed pending redeemCard calldata env (VICTIM_CARD_ID/VICTIM_TO/VICTIM_SIG)."
  echo "This is the live state blocker; no transaction signed or sent."
  exit 0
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
  exec forge script script/BroadcastFrontrun.s.sol:BroadcastFrontrun --rpc-url "${PRIVATE_RPC_URL:-$RPC}" --broadcast -vvv
else
  # Explicitly force simulation branch even if env has CONFIRM_BROADCAST=YES
  CONFIRM_BROADCAST=NO forge script script/BroadcastFrontrun.s.sol:BroadcastFrontrun --rpc-url "$RPC" -vvv
fi
