#!/usr/bin/env bash
# Guarded broadcast wrapper for EX-173. Requires explicit env gates and PRIVATE_KEY.
set -euo pipefail
cd "$(dirname "$0")"
[ "${CONFIRM_BROADCAST:-}" = "YES_BROADCAST_EX-173" ] || { echo "ABORT: set CONFIRM_BROADCAST=YES_BROADCAST_EX-173" >&2; exit 1; }
[ "${EX173_ACK_NO_GO:-}" = "YES_I_UNDERSTAND_NO_GO" ] || { echo "ABORT: set EX173_ACK_NO_GO=YES_I_UNDERSTAND_NO_GO (NO-GO verdict)" >&2; exit 1; }
[ -n "${PRIVATE_KEY:-}" ] || { echo "ABORT: PRIVATE_KEY env required" >&2; exit 1; }
case "${1:-}" in
  start) exec "$(dirname "$0")/run.sh" --broadcast-start ;;
  sell) exec "$(dirname "$0")/run.sh" --broadcast-sell ;;
  *) echo "usage: $0 {start|sell}" >&2; exit 2 ;;
esac
