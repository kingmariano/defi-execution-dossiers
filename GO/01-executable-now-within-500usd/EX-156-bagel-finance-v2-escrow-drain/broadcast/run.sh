#!/usr/bin/env bash
# EX-156 Bagel Finance V2 (TON) guarded launcher.
# Default = DRY-RUN (live preflight reads + unsigned message bodies; nothing signed/sent).
# Broadcast requires --broadcast AND CONFIRM_BROADCAST=YES AND TON_MNEMONIC in env.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEPS_DIR="${EX156_DEPS_DIR:-/tmp/ex156-tx-deps}"
if [ ! -d "$DEPS_DIR/node_modules/@ton/ton" ]; then
  npm install --prefix "$DEPS_DIR" --silent @ton/ton @ton/core @ton/crypto
fi
export NODE_PATH="$DEPS_DIR/node_modules${NODE_PATH:+:$NODE_PATH}"
if [ -z "${TON_RPC_URL:-}" ]; then
  echo "ERROR: export TON_RPC_URL (Toncenter v2 JSON-RPC endpoint; keep any API key in TON_API_KEY env only)" >&2
  exit 2
fi
if [[ "${1:-}" == "--broadcast" ]]; then
  [[ "${CONFIRM_BROADCAST:-}" == "YES" ]] || { echo "ABORT: live broadcast requires CONFIRM_BROADCAST=YES" >&2; exit 2; }
  [[ -n "${TON_MNEMONIC:-}" ]] || { echo "ABORT: live broadcast requires TON_MNEMONIC env var" >&2; exit 2; }
fi
exec node "$SCRIPT_DIR/exploit.cjs" "$@"
