#!/usr/bin/env bash
# Explicit broadcast entrypoint for EX-361 (NO-GO; double confirmation required).
set -euo pipefail
cd "$(dirname "$0")"
if [ "${CONFIRM_BROADCAST:-}" != "YES" ] || [ "${ALLOW_NOGO_EX361:-}" != "YES" ]; then
  echo "ABORT: set CONFIRM_BROADCAST=YES and ALLOW_NOGO_EX361=YES to broadcast (NO-GO: unprivileged value \$0; holder-only \$199.16)." >&2
  exit 1
fi
exec ./run.sh --broadcast "$@"
