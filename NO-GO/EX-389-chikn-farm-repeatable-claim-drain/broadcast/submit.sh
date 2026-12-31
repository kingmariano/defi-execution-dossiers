#!/usr/bin/env bash
# EX-389 submission wrapper. Default dry-run. Broadcast requires CONFIRM_BROADCAST=YES and env keys only.
set -euo pipefail
cd "$(dirname "$0")"
MODE="${1:---dry-run}"
if [ "$MODE" = "--dry-run" ] || [ -z "$MODE" ]; then
  exec bash run.sh --dry-run
fi
if [ "${CONFIRM_BROADCAST:-}" != "YES" ]; then
  echo "Refusing to broadcast: set CONFIRM_BROADCAST=YES. Nothing sent." >&2
  exit 1
fi
: "${PRIVATE_KEY:?set PRIVATE_KEY in env}"
: "${PRIVATE_RPC_URL:?set PRIVATE_RPC_URL}"
: "${FARM_ADDRESS:?set FARM_ADDRESS}"
: "${STEP:?set STEP=prime|stake|claim|withdraw}"
exec bash run.sh --broadcast
