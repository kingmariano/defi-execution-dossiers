#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

: "${RPC_URL:?Set RPC_URL to a Gensyn mainnet (chain id 685689) RPC endpoint}"

ACTION="${ACTION:-buy}"
CONFIRM="${CONFIRM_BROADCAST:-NO}"

if [[ "$ACTION" != "buy" && "$ACTION" != "resolve" && "$ACTION" != "liquidate" ]]; then
  echo "ACTION must be buy, resolve or liquidate" >&2
  exit 2
fi

if [[ "$CONFIRM" == "YES" ]]; then
  : "${PRIVATE_KEY:?Set PRIVATE_KEY in the environment for broadcast; never put it in a file}"
  export SIMULATE=false
  echo "BROADCAST MODE: ACTION=$ACTION (CONFIRM_BROADCAST=YES). Sending real transactions."
  if [[ "$ACTION" == "buy" ]]; then
    forge script script/Broadcast.s.sol --rpc-url "$RPC_URL" --broadcast -vvvv
  else
    ACTION="$ACTION" forge script script/Settle.s.sol --rpc-url "$RPC_URL" --broadcast -vvvv
  fi
else
  export SIMULATE=true
  echo "DRY-RUN/SIMULATION MODE (no transactions sent). Set CONFIRM_BROADCAST=YES to broadcast."
  if [[ "$ACTION" == "buy" ]]; then
    forge script script/Broadcast.s.sol -vvvv
  else
    ACTION="$ACTION" forge script script/Settle.s.sol -vvvv
  fi
fi
