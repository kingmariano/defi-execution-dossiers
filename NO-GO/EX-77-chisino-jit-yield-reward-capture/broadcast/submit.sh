#!/usr/bin/env bash
# EX-77 explicit broadcast wrapper. Requires CONFIRM_BROADCAST=YES_BROADCAST_EX77
# and ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_EX77_LIVE_NO_GO (live state is NO-GO).
set -euo pipefail
if [ "${CONFIRM_BROADCAST:-}" != "YES_BROADCAST_EX77" ]; then
  echo "ABORT: set CONFIRM_BROADCAST=YES_BROADCAST_EX77 to broadcast" >&2; exit 1
fi
exec "$(dirname "$0")/run.sh" --broadcast "$@"
