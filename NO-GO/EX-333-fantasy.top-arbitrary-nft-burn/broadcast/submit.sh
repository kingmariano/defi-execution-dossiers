#!/usr/bin/env bash
# Wrapper: same guards as run.sh. Broadcast only with explicit confirmation env + PRIVATE_KEY.
set -euo pipefail
cd "$(dirname "$0")"
if [[ "${1:-}" == "--broadcast" ]]; then
  : "${CONFIRM_BROADCAST:?ABORT: export CONFIRM_BROADCAST=YES_BROADCAST_EX333 for live broadcast}"
  [[ "$CONFIRM_BROADCAST" == "YES_BROADCAST_EX333" ]] || { echo "ABORT: wrong CONFIRM_BROADCAST value" >&2; exit 2; }
  : "${PRIVATE_KEY:?ABORT: export PRIVATE_KEY locally}"
  exec ./run.sh --broadcast
else
  exec ./run.sh "$@"
fi
