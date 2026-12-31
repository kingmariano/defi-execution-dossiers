#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
MODE="${1:---dry-run}"
: "${RPC_URL:?set RPC_URL to a Cronos mainnet RPC (chain id 25); do not embed API keys in files}"
if [ "$MODE" = "--dry-run" ]; then
  env -u PRIVATE_KEY forge script script/Exploit276.s.sol:Exploit276 \
    --rpc-url "$RPC_URL" --fork-block-number 114731086 -vv
elif [ "$MODE" = "--broadcast" ]; then
  [ "${CONFIRM_BROADCAST:-}" = "YES" ] || { echo "REFUSING: set CONFIRM_BROADCAST=YES to broadcast"; exit 1; }
  : "${PRIVATE_KEY:?set PRIVATE_KEY in env (never in files)}"
  forge script script/Exploit276.s.sol:Exploit276 --rpc-url "$RPC_URL" --broadcast --slow -vv
else
  echo "usage: $0 [--dry-run|--broadcast]" >&2; exit 2
fi
