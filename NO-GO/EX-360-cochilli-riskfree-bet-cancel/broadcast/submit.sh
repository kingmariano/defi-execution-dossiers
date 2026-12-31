#!/usr/bin/env bash
# Explicit broadcast entrypoint for EX-360 (NO-GO; double confirmation required).
set -euo pipefail
cd "$(dirname "$0")"
if [ "${CONFIRM_BROADCAST:-}" != "YES" ] || [ "${ALLOW_NOGO_EX360:-}" != "YES" ]; then
  echo "ABORT: set CONFIRM_BROADCAST=YES and ALLOW_NOGO_EX360=YES to broadcast (NO-GO: max net ~\$0.89)." >&2
  exit 1
fi
exec ./run.sh --broadcast "$@"
