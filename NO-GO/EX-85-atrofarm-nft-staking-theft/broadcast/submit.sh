#!/usr/bin/env bash
# Explicit broadcast entrypoint. Requires CONFIRM_BROADCAST=YES_BROADCAST_EX85.
set -euo pipefail
if [ "${CONFIRM_BROADCAST:-}" != "YES_BROADCAST_EX85" ]; then
  echo "ABORT: set CONFIRM_BROADCAST=YES_BROADCAST_EX85 to broadcast" >&2
  exit 1
fi
exec "$(dirname "$0")/run.sh" --broadcast "$@"
