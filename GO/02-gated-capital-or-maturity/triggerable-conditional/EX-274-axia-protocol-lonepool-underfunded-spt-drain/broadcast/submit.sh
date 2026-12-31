#!/usr/bin/env bash
# Guarded broadcast wrapper for EX-274.
# Never pass keys on the command line; PRIVATE_KEY and RPC_URL are read from the environment.
set -euo pipefail
cd "$(dirname "$0")"

PHASE="${PHASE:-}"
if [[ "$PHASE" != "stake" && "$PHASE" != "claim" ]]; then
  echo "Usage: PHASE=stake|claim CONFIRM_BROADCAST=YES PRIVATE_KEY=... RPC_URL=... ./submit.sh" >&2
  exit 64
fi
if [[ "${CONFIRM_BROADCAST:-}" != "YES" ]]; then
  echo "REFUSING broadcast: export CONFIRM_BROADCAST=YES explicitly." >&2
  exit 2
fi
if [[ -z "${PRIVATE_KEY:-}" ]]; then
  echo "REFUSING broadcast: PRIVATE_KEY is not set in the environment." >&2
  exit 2
fi
echo "Submitting guarded EX-274 PHASE=${PHASE} on Polygon (chainId 137)." >&2
exec ./run.sh --broadcast
