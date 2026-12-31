#!/usr/bin/env bash
# Explicit broadcast wrapper for EX-68; delegates to run.sh --broadcast with identical gates.
set -euo pipefail
if [ "${CONFIRM_BROADCAST:-}" != "YES_BROADCAST_EX68" ]; then
  echo "ABORT: set CONFIRM_BROADCAST=YES_BROADCAST_EX68 to broadcast" >&2
  exit 1
fi
exec "$(dirname "$0")/run.sh" --broadcast "$@"
