#!/usr/bin/env bash
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MODE="--dry-run"
for a in "$@"; do
  case "$a" in
    --dry-run) MODE="--dry-run" ;;
    --broadcast) MODE="--broadcast" ;;
    *) echo "usage: ./run.sh [--dry-run|--broadcast]" >&2; exit 2 ;;
  esac
done
: "${RPC_URL:?Set RPC_URL to a BSC RPC endpoint (never commit key-bearing URLs)}"
if [[ "$MODE" == "--broadcast" ]]; then
  [[ "${CONFIRM_BROADCAST:-}" == "I_UNDERSTAND_BROADCAST_OWN_FUNDS" ]] || { echo "Refusing: export CONFIRM_BROADCAST=I_UNDERSTAND_BROADCAST_OWN_FUNDS" >&2; exit 2; }
  : "${PRIVATE_KEY:?PRIVATE_KEY env var required for broadcast}"
fi
DEPS="${TMPDIR:-/tmp}/suter_broadcast_deps"
if [[ ! -d "$DEPS/node_modules/web3" ]]; then
  mkdir -p "$DEPS"
  npm install --prefix "$DEPS" --no-audit --no-fund --silent bn.js elliptic web3-eth-abi web3-utils bignumber.js web3@1.5.3 >/dev/null
fi
export NODE_PATH="$DEPS/node_modules${NODE_PATH:+:$NODE_PATH}"
POOLS="${POOLS:-BNB_V2,BUSD_V2,CAKE_V2,SUTER_V2}"
IFS=',' read -ra ARR <<< "$POOLS"
for p in "${ARR[@]}"; do
  POOL="$p" node "$HERE/attack.js" "$MODE"
done
