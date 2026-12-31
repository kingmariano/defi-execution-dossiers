#!/usr/bin/env bash
# EX-312 explicit broadcast wrapper (NO-GO gate: only works with the historical claimant key).
set -euo pipefail
if [ "${CONFIRM_BROADCAST:-}" != "YES_BROADCAST_EX312_CONDITIONAL_KEY" ]; then
  echo "ABORT: set CONFIRM_BROADCAST=YES_BROADCAST_EX312_CONDITIONAL_KEY (and PRIVATE_KEY of 0x611909...) to broadcast" >&2
  exit 1
fi
exec "$(dirname "$0")/run.sh" --broadcast "$@"
