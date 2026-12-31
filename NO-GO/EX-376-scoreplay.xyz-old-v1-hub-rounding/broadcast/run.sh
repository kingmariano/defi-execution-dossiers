#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
: "${RPC_URL:?set RPC_URL (Base RPC; use an env var, never put a key-bearing URL in files)}"
MODE="dry-run"
if [ "${1:-}" = "--broadcast" ]; then MODE="broadcast"; fi
if [ "$MODE" = "broadcast" ]; then
  if [ "${CONFIRM_BROADCAST:-}" != "YES" ]; then
    echo "REFUSING: set CONFIRM_BROADCAST=YES explicitly to broadcast (NO-GO dust path)." >&2
    exit 2
  fi
  if [ "${ACK_DUST_ONLY:-}" != "YES" ]; then
    echo "REFUSING: this is a NO-GO dust extraction (~$0.07 net). Set ACK_DUST_ONLY=YES to confirm." >&2
    exit 2
  fi
  : "${PRIVATE_KEY:?set PRIVATE_KEY in the environment (never commit or print it)}"
  echo "BROADCAST MODE: 51 transactions on Base. Expected gross 0.00011851125 ETH; net < $0.20."
  CONFIRM_BROADCAST=YES ACK_DUST_ONLY=YES forge script script/ScorePlayExploit.s.sol:ScorePlayExploit --rpc-url "$RPC_URL" --broadcast -vvvv
else
  echo "DRY-RUN (simulation only, no transactions sent). Dummy key 1 is used when PRIVATE_KEY is not set."
  forge script script/ScorePlayExploit.s.sol:ScorePlayExploit --rpc-url "$RPC_URL" -vv
fi
