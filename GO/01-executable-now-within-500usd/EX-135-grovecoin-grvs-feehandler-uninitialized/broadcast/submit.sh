#!/usr/bin/env bash
# Explicit broadcast wrapper for EX-135. Refuses unless CONFIRM_BROADCAST is set.
set -euo pipefail
cd "$(dirname "$0")"
if [ "${CONFIRM_BROADCAST:-}" != "YES_I_UNDERSTAND_BROADCAST" ]; then
  echo "REFUSED: broadcast requires CONFIRM_BROADCAST=YES_I_UNDERSTAND_BROADCAST"; exit 1
fi
: "${RPC_URL:?set RPC_URL (private RPC for ordering protection; env only)}"
: "${PRIVATE_KEY:?set PRIVATE_KEY in env (never passed on the command line)}"
exec ./run.sh --broadcast
