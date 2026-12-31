#!/usr/bin/env bash
# EX-313 explicit broadcast wrapper. Requires CONFIRM_BROADCAST and ACKNOWLEDGE_NO_GO gates.
set -euo pipefail
if [ "${CONFIRM_BROADCAST:-}" != "YES_I_UNDERSTAND_EX313_NO_GO" ] || [ "${ACKNOWLEDGE_NO_GO:-}" != "YES_I_UNDERSTAND_EX313_NO_GO" ]; then
  echo "ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX313_NO_GO and ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_EX313_NO_GO" >&2
  exit 1
fi
exec "$(dirname "$0")/run.sh" --broadcast "$@"
