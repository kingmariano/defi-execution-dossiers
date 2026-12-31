#!/usr/bin/env bash
# EX-142 explicit broadcast wrapper. Same safety gate as run.sh --broadcast.
set -euo pipefail
cd "$(dirname "$0")"
if [[ "${CONFIRM_BROADCAST:-}" != "YES" ]]; then
  echo "REFUSING submit: export CONFIRM_BROADCAST=YES and verify the unsigned_txs.json + dry-run first." >&2
  exit 2
fi
if [[ "${PRIVATE_KEY:-}" == "" || "${RPC_URL:-}" == "" ]]; then
  echo "REFUSING submit: PRIVATE_KEY and RPC_URL must be set in the environment." >&2
  exit 2
fi
exec ./run.sh --broadcast
