#!/usr/bin/env bash
# EX-71 explicit broadcast entrypoint. Requires CONFIRM_BROADCAST=YES_BROADCAST_EX71.
# Do not invoke from a public mempool; set RPC_URL to a private submission endpoint.
set -euo pipefail
if [ "${CONFIRM_BROADCAST:-}" != "YES_BROADCAST_EX71" ]; then
  echo "ABORT: set CONFIRM_BROADCAST=YES_BROADCAST_EX71 to broadcast" >&2; exit 1
fi
exec "$(dirname "$0")/run.sh" --broadcast "$@"
