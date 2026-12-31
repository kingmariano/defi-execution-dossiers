#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
: "${RPC_URL:?set RPC_URL (Robinhood Chain RPC; use env var, never put a key-bearing URL in files)}"
export ACTION="${ACTION:-preflight}"
export PAD="${PAD:-0x8f6782c5Aa37804d08a9b7bf3984Ff3245Fd6cD4}"
MODE="dry-run"
if [ "${1:-}" = "--broadcast" ]; then MODE="broadcast"; fi
if [ "$MODE" = "broadcast" ]; then
  if [ "${CONFIRM_BROADCAST:-}" != "YES" ]; then
    echo "REFUSING: set CONFIRM_BROADCAST=YES explicitly to broadcast (NO-GO unless a victim already armed a token)." >&2
    exit 2
  fi
  if [ "${ACK_NO_GO:-}" != "YES" ]; then
    echo "REFUSING: this path is NO-GO without a victim. Set ACK_NO_GO=YES to confirm." >&2
    exit 2
  fi
  : "${PRIVATE_KEY:?set PRIVATE_KEY in env (never commit or print it)}"
  echo "BROADCAST MODE: action=$ACTION pad=$PAD. Read README abort conditions first."
  CONFIRM_BROADCAST=YES ACK_NO_GO=YES forge script script/StonkStaleAbort.s.sol:StonkStaleAbort --rpc-url "$RPC_URL" --broadcast -vvvv
else
  echo "DRY-RUN (simulation only, no transactions sent). Dummy key 1 used when PRIVATE_KEY is not set. ACTION=$ACTION PAD=$PAD"
  forge script script/StonkStaleAbort.s.sol:StonkStaleAbort --rpc-url "$RPC_URL" -vv
fi
