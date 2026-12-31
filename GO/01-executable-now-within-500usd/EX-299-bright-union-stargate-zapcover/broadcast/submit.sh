#!/usr/bin/env bash
# Private-mempool submission wrapper for EX-299.
# Defaults to dry-run. Broadcast only with CONFIRM_BROADCAST=YES and keys in env.
set -euo pipefail
cd "$(dirname "$0")"
if [ "${1:-}" = "--dry-run" ] || [ -z "${1:-}" ]; then
  exec bash run.sh --dry-run
fi
if [ "${CONFIRM_BROADCAST:-}" != "YES" ]; then
  echo "Set CONFIRM_BROADCAST=YES to broadcast. Nothing sent." >&2
  exit 1
fi
: "${PRIVATE_KEY:?set PRIVATE_KEY}"
: "${PRIVATE_RPC_URL:?set PRIVATE_RPC_URL (e.g. Flashbots Protect or MEV Blocker)}"
exec bash run.sh --broadcast
