#!/usr/bin/env bash
# EX-78 explicit broadcast wrapper. Requires CONFIRM_BROADCAST=YES_BROADCAST_EX78
# and ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_NO_EXIT_EX78 (verdict NO-GO: no observable NFT exit).
set -euo pipefail
if [ "${CONFIRM_BROADCAST:-}" != "YES_BROADCAST_EX78" ]; then
  echo "ABORT: set CONFIRM_BROADCAST=YES_BROADCAST_EX78 to broadcast" >&2; exit 1
fi
exec "$(dirname "$0")/run.sh" --broadcast "$@"
