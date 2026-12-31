#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ "${CONFIRM_BROADCAST:-}" != "YES" ]]; then
  echo "Refusing: set CONFIRM_BROADCAST=YES plus stage-appropriate signing env vars." >&2
  echo "Dry-run default: ./run.sh stage1" >&2
  exit 2
fi
: "${RPC_URL:?RPC_URL required}"
exec ./run.sh "${1:-stage1}" --broadcast
