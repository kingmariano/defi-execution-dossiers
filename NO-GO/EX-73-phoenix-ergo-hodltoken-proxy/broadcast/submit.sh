#!/usr/bin/env bash
# Explicit broadcast entrypoint for EX-73. Requires CONFIRM_BROADCAST=YES_EX73.
set -euo pipefail
if [ "${CONFIRM_BROADCAST:-}" != "YES_EX73" ]; then
  echo "ABORT: set CONFIRM_BROADCAST=YES_EX73 to broadcast" >&2
  exit 1
fi
exec "$(dirname "$0")/run.sh" --broadcast "$@"
