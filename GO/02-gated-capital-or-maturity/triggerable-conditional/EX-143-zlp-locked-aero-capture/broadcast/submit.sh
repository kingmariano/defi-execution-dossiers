#!/usr/bin/env bash
# EX-143 explicit broadcast wrapper: only runs one named PHASE per invocation.
set -euo pipefail
cd "$(dirname "$0")"
if [[ "${CONFIRM_BROADCAST:-}" != "YES" ]]; then
  echo "REFUSING submit: export CONFIRM_BROADCAST=YES after completing the phase dry-run." >&2
  exit 2
fi
if [[ "${PRIVATE_KEY:-}" == "" || "${RPC_URL:-}" == "" ]]; then
  echo "REFUSING submit: PRIVATE_KEY and RPC_URL must be set in the environment." >&2
  exit 2
fi
if [[ "${PHASE:-}" == "" ]]; then
  echo "REFUSING submit: set PHASE=deposit|compound|withdraw" >&2
  exit 2
fi
exec ./run.sh --broadcast
