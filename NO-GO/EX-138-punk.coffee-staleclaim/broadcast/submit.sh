#!/usr/bin/env bash
# Guarded submit wrapper for EX-138. Package is NO-GO: requires stale holder action.
# Default dry-run. Never place keys in files.
set -euo pipefail
cd "$(dirname "$0")"
if [[ "${CONFIRM_BROADCAST:-NO}" != "YES" ]]; then
  echo "REFUSING: CONFIRM_BROADCAST=YES required; running dry-run proof instead." >&2
  exec ./run.sh --dry-run
fi
: "${PRIVATE_KEY:?PRIVATE_KEY env (fresh recipient) required}"
: "${RPC_URL:?RPC_URL env required}"
exec ./run.sh --broadcast
