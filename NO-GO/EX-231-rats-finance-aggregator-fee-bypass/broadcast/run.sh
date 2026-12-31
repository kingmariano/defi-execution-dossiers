#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

if [[ "${CONFIRM_BROADCAST:-}" == "YES_I_UNDERSTAND_EX231" ]]; then
  : "${RPC_URL:?EX-231: set RPC_URL (BSC mainnet RPC; do not store key-bearing URLs in files)}"
  : "${PRIVATE_KEY:?EX-231: set PRIVATE_KEY in env for broadcast}"
  if [[ -n "${PRIVATE_RPC_URL:-}" ]]; then
    SEND_RPC="$PRIVATE_RPC_URL"
    echo "[EX-231] BROADCAST CONFIRMED — using PRIVATE_RPC_URL private submission endpoint"
  else
    SEND_RPC="$RPC_URL"
    echo "[EX-231] BROADCAST CONFIRMED — using PUBLIC RPC_URL; front-running/sandwich risk exists (see README)"
  fi
  EXTRA=(--broadcast)
else
  : "${RPC_URL:?EX-231: set RPC_URL (BSC mainnet RPC); dry-run still performs preflight reads}"
  SEND_RPC="$RPC_URL"
  EXTRA=()
  echo "[EX-231] DRY RUN (default): preflight reads only; NO transaction will be signed or sent"
fi

forge script script/RatsFeeBypass.s.sol:RatsFeeBypass \
  --rpc-url "$SEND_RPC" \
  -vvvv \
  "${EXTRA[@]}"
