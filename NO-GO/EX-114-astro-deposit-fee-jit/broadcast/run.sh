#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
MODE="dry-run"
for arg in "$@"; do
  case "$arg" in
    --dry-run) MODE="dry-run" ;;
    --broadcast) MODE="broadcast" ;;
    *) echo "usage: ./run.sh [--dry-run|--broadcast]" >&2; exit 2 ;;
  esac
done
if [ "$MODE" = "broadcast" ]; then
  exec ./submit.sh --broadcast
fi
: "${RPC_URL:?export RPC_URL to a Robinhood Chain RPC endpoint (no key in file)}"
if [ -z "${PRIVATE_KEY:-}" ]; then
  echo "PRIVATE_KEY must be set in env for forge simulation (a dummy test key is fine for preview; never commit a key)" >&2
  exit 2
fi
export STAGE="${STAGE:-preview}"
export DEPOSIT_USDG="${DEPOSIT_USDG:-490000000}"
echo "[dry-run] chain 4663, STAGE=${STAGE}; no transaction will be sent"
forge script AstroConditional.s.sol:AstroConditional --rpc-url "$RPC_URL" -vvvv
