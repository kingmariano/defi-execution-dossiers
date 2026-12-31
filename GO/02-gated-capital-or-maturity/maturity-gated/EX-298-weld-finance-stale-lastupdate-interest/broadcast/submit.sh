#!/usr/bin/env bash
# Guarded Kava submission wrapper for EX-298.
# Default: dry-run. Broadcast only with CONFIRM_BROADCAST=YES and keys from env.
set -euo pipefail
cd "$(dirname "$0")"
PHASE="${1:---dry-run}"
if [ "$PHASE" = "--dry-run" ] || [ -z "$PHASE" ]; then
  exec bash run.sh --dry-run
fi
if [ "${CONFIRM_BROADCAST:-}" != "YES" ]; then
  echo "Set CONFIRM_BROADCAST=YES to broadcast. Nothing sent." >&2
  exit 1
fi
: "${PRIVATE_KEY:?set PRIVATE_KEY}"
: "${RPC_URL:?set RPC_URL}"
case "$PHASE" in
  preage|execute) exec bash run.sh "$PHASE" ;;
  *) echo "usage: bash submit.sh [--dry-run|preage|execute]" >&2; exit 2 ;;
esac
