#!/usr/bin/env bash
# Default is DRY-RUN. Broadcast requires --broadcast AND CONFIRM_BROADCAST=YES, with TON_MNEMONIC in env.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEPS_DIR="${BALUS_DEPS_DIR:-/tmp/balus-tx-deps}"
if [ ! -d "$DEPS_DIR/node_modules/@ton/ton" ]; then
  npm install --prefix "$DEPS_DIR" --silent @ton/ton @ton/core @ton/crypto
fi
export NODE_PATH="$DEPS_DIR/node_modules${NODE_PATH:+:$NODE_PATH}"
if [ -z "${TON_RPC_URL:-}" ]; then
  echo "ERROR: export TON_RPC_URL (Toncenter v2 JSON-RPC endpoint; keep API key in env only)" >&2
  exit 2
fi
exec node "$SCRIPT_DIR/exploit.cjs" "$@"
