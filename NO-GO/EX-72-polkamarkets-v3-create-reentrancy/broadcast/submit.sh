#!/usr/bin/env bash
# EX-72 explicit broadcast entrypoint. Requires CONFIRM_BROADCAST=YES_BROADCAST_EX72 and
# EX72_ACK_ZERO_EXIT=YES_I_UNDERSTAND_NO_CASH_EXIT (NO-GO zero-exit guard).
set -euo pipefail
if [ "${CONFIRM_BROADCAST:-}" != "YES_BROADCAST_EX72" ]; then
  echo "ABORT: set CONFIRM_BROADCAST=YES_BROADCAST_EX72 to broadcast" >&2; exit 1
fi
exec "$(dirname "$0")/run.sh" --broadcast "$@"
