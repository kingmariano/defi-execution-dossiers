#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if [ "${CONFIRM_BROADCAST:-}" != "YES_BROADCAST_EX-200" ]; then
  echo "Refusing to broadcast. Set CONFIRM_BROADCAST=YES_BROADCAST_EX-200 to explicitly confirm." >&2
  exit 1
fi
: "${PRIVATE_KEY:?PRIVATE_KEY must be set in environment}"
: "${RPC_URL:?RPC_URL must be set in environment}"
python3 ./preflight.py
forge script script/Exploit.s.sol:ExploitScript --rpc-url "$RPC_URL" --broadcast --private-key "$PRIVATE_KEY" -vvv
