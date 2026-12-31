#!/usr/bin/env bash
# Broadcast-only wrapper for EX-406. Requires explicit confirmation env + key in env.
set -euo pipefail
cd "$(dirname "$0")"
: "${RPC_URL:?ABORT: export RPC_URL}"
: "${PRIVATE_KEY:?ABORT: export PRIVATE_KEY locally}"
if [ "${CONFIRM_BROADCAST:-}" != "YES_BROADCAST_EX406" ]; then
  echo "ABORT: set CONFIRM_BROADCAST=YES_BROADCAST_EX406 only when you intend to broadcast" >&2; exit 1
fi
./run.sh --broadcast --phase "${EX406_PHASE:-1}"
