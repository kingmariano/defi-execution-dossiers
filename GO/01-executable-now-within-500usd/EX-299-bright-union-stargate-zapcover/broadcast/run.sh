#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
MODE="${1:---dry-run}"
case "$MODE" in
  --dry-run|dry-run)
    : "${BRIGHT_RPC:=${RPC_URL:?set RPC_URL or BRIGHT_RPC}}"
    export BRIGHT_RPC
    forge test --match-path test/BrightZapExploit.t.sol -vv
    ;;
  --broadcast|broadcast)
    if [ "${CONFIRM_BROADCAST:-}" != "YES" ]; then
      echo "Refusing to broadcast: set CONFIRM_BROADCAST=YES" >&2
      exit 1
    fi
    : "${PRIVATE_KEY:?set PRIVATE_KEY in env}"
    : "${PRIVATE_RPC_URL:?set PRIVATE_RPC_URL (Flashbots Protect / MEV Blocker)}"
    CONFIRM_BROADCAST=YES forge script script/Exploit.s.sol:Exploit \
      --rpc-url "$PRIVATE_RPC_URL" --broadcast -vv
    ;;
  *)
    echo "usage: bash run.sh [--dry-run|--broadcast]" >&2
    exit 2
    ;;
esac
