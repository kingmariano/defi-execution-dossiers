#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
# Dry-run by default. Never prints keys. RPC URL must come from env or public seed.
export NEO_RPC_URL="${NEO_RPC_URL:-http://seed1.neo.org:10332}"
if ! node -e "require('@cityofzion/neon-js')" >/dev/null 2>&1; then
  echo "Missing @cityofzion/neon-js. Run: (cd '$PWD' && npm install --no-audit --no-fund)" >&2
  exit 2
fi
if [ "${1:-}" = "--broadcast" ] || [ "${1:-}" = "broadcast" ]; then
  shift
  exec ./submit.sh "$@"
fi
# Accept optional --step <name>; default drain dry-run.
exec node drain.js --dry-run "$@"
