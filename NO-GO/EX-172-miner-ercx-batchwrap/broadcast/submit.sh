#!/usr/bin/env bash
# Guarded broadcast wrapper for EX-172. Requires explicit env gates and PRIVATE_KEY.
set -euo pipefail
cd "$(dirname "$0")"
[ "${CONFIRM_BROADCAST:-}" = "YES_BROADCAST_EX-172" ] || { echo "ABORT: set CONFIRM_BROADCAST=YES_BROADCAST_EX-172" >&2; exit 1; }
[ "${EX172_ACK_NO_GO:-}" = "YES_I_UNDERSTAND_NO_GO" ] || { echo "ABORT: set EX172_ACK_NO_GO=YES_I_UNDERSTAND_NO_GO (NO-GO verdict)" >&2; exit 1; }
[ -n "${PRIVATE_KEY:-}" ] || { echo "ABORT: PRIVATE_KEY env required" >&2; exit 1; }
exec "$(dirname "$0")/run.sh" --broadcast
