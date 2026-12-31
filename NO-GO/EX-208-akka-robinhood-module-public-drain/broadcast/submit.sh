#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

RPC_URL="${RPC_URL:-https://rpc.mainnet.chain.robinhood.com}"
BROADCAST=0
for arg in "$@"; do
  case "$arg" in
    --broadcast) BROADCAST=1 ;;
    --dry-run) BROADCAST=0 ;;
    *) echo "Unknown argument: $arg (use --dry-run or --broadcast)" >&2; exit 2 ;;
  esac
done

if [ "$BROADCAST" = "1" ]; then
  if [ "${CONFIRM_BROADCAST:-}" != "YES" ]; then
    echo "Refusing broadcast. Set CONFIRM_BROADCAST=YES and provide PRIVATE_KEY in env." >&2
    exit 3
  fi
  if [ -z "${PRIVATE_KEY:-}" ]; then
    echo "PRIVATE_KEY env var is required for broadcast (never pass on CLI)." >&2
    exit 4
  fi
  echo "BROADCASTING chain 4663 via RPC_URL env (key from env, not printed)"
  forge script DrainModule.s.sol:DrainModuleScript --rpc-url "$RPC_URL" --broadcast -vvvv
else
  echo "DRY-RUN simulation only (no transaction broadcast). Sender: ${SIM_SENDER:-0x000000000000000000000000000000000000a11c}"
  forge script DrainModule.s.sol:DrainModuleScript --rpc-url "$RPC_URL" -vvvv
fi
