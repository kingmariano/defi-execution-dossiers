#!/usr/bin/env bash
# Broadcast-only wrapper; aborts unless CONFIRM_BROADCAST=1.
set -euo pipefail
cd "$(dirname "$0")"
if [[ "${CONFIRM_BROADCAST:-0}" != "1" ]]; then
  echo "ABORT: submit.sh is broadcast-only. Set CONFIRM_BROADCAST=1 intentionally." >&2
  exit 2
fi
: "${RPC_URL:?RPC_URL required}"
: "${PRIVATE_KEY:?PRIVATE_KEY required in env}"
exec ./run.sh
