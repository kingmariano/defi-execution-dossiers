#!/usr/bin/env bash
# Explicit broadcast entrypoint. Requires CONFIRM_BROADCAST=YES_BROADCAST_EX80.
set -euo pipefail
if [ "${CONFIRM_BROADCAST:-}" != "YES_BROADCAST_EX80" ]; then
  echo "ABORT: set CONFIRM_BROADCAST=YES_BROADCAST_EX80 to broadcast" >&2; exit 1
fi
exec "$(dirname "$0")/run.sh" --broadcast "$@"
