#!/usr/bin/env bash
# Guarded submission wrapper for EX-137. This package is NO-GO (~$1.90 net < $5).
# Never run against a public RPC for value-bearing broadcast unless you accept the risk.
# Requires explicit CONFIRM_BROADCAST=YES and PRIVATE_KEY in env; never put keys in files.
set -euo pipefail
cd "$(dirname "$0")"
if [[ "${CONFIRM_BROADCAST:-NO}" != "YES" ]]; then
  echo "REFUSING: CONFIRM_BROADCAST=YES required. Default dry-run:" >&2
  exec ./run.sh --dry-run
fi
: "${PRIVATE_KEY:?PRIVATE_KEY env required}"
: "${RPC_URL:?RPC_URL env required}"
exec ./run.sh --broadcast
