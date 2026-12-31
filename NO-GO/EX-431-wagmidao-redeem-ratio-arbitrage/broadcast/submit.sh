#!/usr/bin/env bash
# EX-431 guarded broadcast wrapper. Requires CONFIRM_BROADCAST=YES + PRIVATE_KEY.
set -euo pipefail
cd "$(dirname "$0")"
if [ "${CONFIRM_BROADCAST:-NO}" != "YES" ]; then
  echo "REFUSING: set CONFIRM_BROADCAST=YES only after reading ../REPORT.md (NO-GO)" >&2
  exit 2
fi
exec ./run.sh --broadcast
