#!/usr/bin/env bash
set -euo pipefail
if [ "${CONFIRM_BROADCAST:-NO}" != "YES" ]; then
  echo "ABORT: set CONFIRM_BROADCAST=YES only after dry-run review" >&2
  exit 1
fi
exec "$(dirname "$0")/run.sh"
