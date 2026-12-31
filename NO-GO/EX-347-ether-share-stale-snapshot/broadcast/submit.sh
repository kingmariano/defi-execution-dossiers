#!/usr/bin/env bash
# Explicit broadcast entrypoint for EX-347 (NO-GO; requires double confirmation).
set -euo pipefail
cd "$(dirname "$0")"
if [ "${CONFIRM_BROADCAST:-}" != "YES" ] || [ "${ALLOW_NOGO_EX347:-}" != "YES" ]; then
  echo "ABORT: set CONFIRM_BROADCAST=YES and ALLOW_NOGO_EX347=YES to broadcast (NO-GO: expected net now \$0)." >&2
  exit 1
fi
exec ./run.sh --broadcast "$@"
