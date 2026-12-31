#!/usr/bin/env bash
set -euo pipefail
DIR="$(cd "$(dirname "$0")" && pwd)"
MODE="${1:---dry-run}"
export NEAR_RPC_URL="${NEAR_RPC_URL:-https://free.rpc.fastnear.com}"
if [ "$MODE" = "--broadcast" ]; then
  : "${CONFIRM_BROADCAST:?Set CONFIRM_BROADCAST=YES_I_UNDERSTAND_LIVE_NEAR_TXS to broadcast}"
  : "${NEAR_SENDER_ACCOUNT:?Set NEAR_SENDER_ACCOUNT (owner/sender)}"
  : "${NEAR_RECEIVER_ACCOUNT:?Set NEAR_RECEIVER_ACCOUNT (receiver)}"
  : "${NEAR_SENDER_PRIVATE_KEY:?Set NEAR_SENDER_PRIVATE_KEY in env (never in files)}"
  : "${NEAR_RECEIVER_PRIVATE_KEY:?Set NEAR_RECEIVER_PRIVATE_KEY in env (never in files)}"
fi
cd "$DIR"
if [ ! -d node_modules ]; then
  echo "NOTE: run 'npm install --no-save' in $DIR once for broadcast signing (near-api-js 5.1.1); dry-run needs no dependencies." >&2
fi
node "$DIR/exploit.mjs" "$MODE"
