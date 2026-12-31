#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ "${CONFIRM_BROADCAST:-}" != "YES" ]]; then
  echo "Refusing: set CONFIRM_BROADCAST=YES, PRIVATE_KEY, RPC_URL, and (for stage2) BOND_ID." >&2
  echo "Dry-run default: ./run.sh stage1" >&2
  exit 2
fi
: "${PRIVATE_KEY:?PRIVATE_KEY required}"
: "${RPC_URL:?RPC_URL required}"
exec ./run.sh "${1:-stage1}" --broadcast
