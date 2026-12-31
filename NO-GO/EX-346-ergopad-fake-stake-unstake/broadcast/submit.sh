#!/usr/bin/env bash
# Explicit broadcast entrypoint for EX-346 (NO-GO; requires double env confirmation).
set -euo pipefail
cd "$(dirname "$0")"
if [ "${CONFIRM_BROADCAST:-}" != "YES_EX346" ] || [ "${ALLOW_NOGO_EX346:-}" != "YES" ]; then
  echo "ABORT: set CONFIRM_BROADCAST=YES_EX346 and ALLOW_NOGO_EX346=YES to broadcast (NO-GO: max net \$0.84 < \$5; Rosen min fee \$10)." >&2
  exit 1
fi
exec ./run.sh --broadcast "$@"
