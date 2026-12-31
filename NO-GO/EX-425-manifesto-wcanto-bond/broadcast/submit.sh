#!/usr/bin/env bash
# Guarded submission wrapper. Aborts unless CONFIRM_BROADCAST=1 and STAGE is set.
set -euo pipefail
cd "$(dirname "$0")"
if [[ "${CONFIRM_BROADCAST:-0}" != "1" ]]; then
  echo "ABORT: submit.sh is broadcast-only. Set CONFIRM_BROADCAST=1 intentionally." >&2
  exit 2
fi
: "${RPC_URL:?RPC_URL required}"
: "${PRIVATE_KEY:?PRIVATE_KEY required in env}"
: "${STAGE:?STAGE=1 or 2 required}"
exec ./run.sh
