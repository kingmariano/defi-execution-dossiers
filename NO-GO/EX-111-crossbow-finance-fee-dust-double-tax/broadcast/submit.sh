#!/usr/bin/env bash
# Explicit broadcast entrypoint. Requires CONFIRM_BROADCAST=YES_BROADCAST_EX111.
set -euo pipefail
if [ "${CONFIRM_BROADCAST:-}" != "YES_BROADCAST_EX111" ]; then
  echo "ABORT: set CONFIRM_BROADCAST=YES_BROADCAST_EX111 to broadcast" >&2; exit 1
fi
exec "$(dirname "$0")/run.sh" --broadcast "$@"
