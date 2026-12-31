#!/usr/bin/env bash
# Explicit guarded broadcast entrypoint. No key or RPC URL is stored in this file.
set -euo pipefail
cd "$(dirname "$0")"
if [ "${CONFIRM_BROADCAST:-}" != "YES" ] || [ "${BCAST:-}" != "YES" ]; then
  echo "Refusing to broadcast: set CONFIRM_BROADCAST=YES and BCAST=YES explicitly."; exit 2
fi
: "${RPC_URL:?set RPC_URL}"
: "${PRIVATE_KEY:?set PRIVATE_KEY}"
exec ./run.sh --broadcast
