#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
DEPS_DIR="${EX283_DEPS_DIR:-/tmp/ex283-ton-deps}"
if [[ ! -d "$DEPS_DIR/node_modules/@ton/ton" ]]; then
  echo "[setup] installing @ton SDK into $DEPS_DIR (outside report folder)"
  mkdir -p "$DEPS_DIR"
  cp ton_script/package.json "$DEPS_DIR/package.json"
  (cd "$DEPS_DIR" && npm install --no-audit --no-fund >/dev/null)
fi
export NODE_PATH="$DEPS_DIR/node_modules${NODE_PATH:+:$NODE_PATH}"
cd ton_script
exec "$DEPS_DIR/node_modules/.bin/ts-node" --transpile-only execute.ts
