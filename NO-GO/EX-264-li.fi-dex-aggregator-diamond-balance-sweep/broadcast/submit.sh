#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [[ "${CONFIRM_BROADCAST:-}" != "YES" ]]; then
  echo "REFUSING: set CONFIRM_BROADCAST=YES and re-run to broadcast. Dry-run: ./run.sh" >&2
  exit 1
fi
: "${PRIVATE_KEY:?set PRIVATE_KEY in env}"
: "${RPC_URL:?set RPC_URL in env}"
exec env CONFIRM_BROADCAST=YES "$ROOT/run.sh"
