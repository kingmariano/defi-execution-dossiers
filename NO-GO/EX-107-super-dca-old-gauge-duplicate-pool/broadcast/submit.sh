#!/usr/bin/env bash
# Guarded broadcast wrapper for EX-107. Requires explicit CONFIRM_BROADCAST=YES and env keys/RPCs.
set -euo pipefail
cd "$(dirname "$0")"
[[ "${CONFIRM_BROADCAST:-}" == "YES" ]] || { echo "ABORT: set CONFIRM_BROADCAST=YES only when ready to broadcast" >&2; exit 2; }
[[ -n "${PRIVATE_KEY:-}" && -n "${PRIVATE_RPC_URL:-}" && -n "${RPC_URL:-}" ]] || { echo "ABORT: PRIVATE_KEY, RPC_URL and PRIVATE_RPC_URL must be set in env" >&2; exit 2; }
exec ./run.sh --broadcast
