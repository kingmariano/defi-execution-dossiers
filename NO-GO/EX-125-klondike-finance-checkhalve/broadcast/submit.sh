#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
: "${CONFIRM_BROADCAST:=NO}"
if [ "$CONFIRM_BROADCAST" != "YES" ]; then
  echo "ABORT: submit.sh requires CONFIRM_BROADCAST=YES in env (default is dry-run)" >&2
  echo "For dry-run, use ./run.sh" >&2
  exit 1
fi
: "${PRIVATE_KEY:?Set PRIVATE_KEY in env (never stored in files)}"
: "${RPC_URL:?Set RPC_URL to a mainnet RPC}"
: "${BROADCAST_RPC_URL:?Set BROADCAST_RPC_URL to a private endpoint (Flashbots Protect / MEV Blocker) or use RPC_URL}"
forge script src/Exploit.s.sol:Exploit --fork-url "$RPC_URL" --broadcast --rpc-url "$BROADCAST_RPC_URL" -vvv
