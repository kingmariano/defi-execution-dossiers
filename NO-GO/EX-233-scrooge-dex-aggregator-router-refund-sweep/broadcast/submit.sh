#!/usr/bin/env bash
set -euo pipefail
if [ "${CONFIRM_BROADCAST:-}" != "YES" ]; then
  echo "ABORT: submit.sh requires explicit CONFIRM_BROADCAST=YES" >&2
  exit 1
fi
: "${PRIVATE_KEY:?set PRIVATE_KEY in env}"
: "${RPC_URL:?set RPC_URL in env (Robinhood Chain sequencer/private endpoint where available)}"
exec "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/run.sh" --broadcast
