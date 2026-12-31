#!/usr/bin/env bash
set -euo pipefail
if [ "${CONFIRM_BROADCAST:-NO}" != "YES" ]; then
  echo "ABORT: set CONFIRM_BROADCAST=YES only after dry-run review and funding" >&2
  exit 1
fi
: "${MNEMONIC:?Set MNEMONIC in env (or PRIVATE_KEY) - never commit keys}"
exec "$(dirname "$0")/run.sh" "$@" --broadcast
