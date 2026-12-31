#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
# Explicit confirmation gate; key read only from env and never printed.
if [ "${CONFIRM_BROADCAST:-}" != "YES" ]; then
  echo "Refusing to broadcast: set CONFIRM_BROADCAST=YES explicitly." >&2
  exit 3
fi
if [ -z "${NEO_PRIVATE_KEY:-}" ]; then
  echo "Refusing to broadcast: NEO_PRIVATE_KEY env is not set." >&2
  exit 4
fi
export NEO_RPC_URL="${NEO_RPC_URL:-http://seed1.neo.org:10332}"
if ! node -e "require('@cityofzion/neon-js')" >/dev/null 2>&1; then
  echo "Missing @cityofzion/neon-js. Run: (cd '$PWD' && npm install --no-audit --no-fund)" >&2
  exit 2
fi
STEP="${1:-drain}"
# Optional private/no-public-mempool: set NEO_RPC_URL to your own N3 node endpoint.
exec node drain.js --broadcast --step "$STEP"
