#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
# Dry-run by default; never prints keys.
export SOLANA_RPC_URL="${SOLANA_RPC_URL:-https://api.mainnet-beta.solana.com}"
if [ "${1:-}" = "--broadcast" ] || [ "${1:-}" = "broadcast" ]; then
  shift
  exec ./submit.sh "$@"
fi
exec python3 godl_strategy.py "$@"
