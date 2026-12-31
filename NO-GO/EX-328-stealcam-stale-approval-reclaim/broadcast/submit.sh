#!/usr/bin/env bash
# EX-328 guarded submit wrapper. Default: dry-run. Broadcast requires explicit confirmation + key env.
set -euo pipefail
cd "$(dirname "$0")"

if [[ "${1:-}" == "--broadcast" ]]; then
  [[ "${CONFIRM_BROADCAST:-}" == "YES_I_UNDERSTAND_EX328_NO_GO" ]] || { echo "ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX328_NO_GO for broadcast" >&2; exit 2; }
  [[ -n "${PRIVATE_KEY:-}" ]] || { echo "ABORT: PRIVATE_KEY env var required for broadcast" >&2; exit 2; }
  [[ -n "${RPC_URL:-}" ]] || { echo "ABORT: RPC_URL env var required" >&2; exit 2; }
  echo "Broadcast requested. NOTE: EX-328 is NO-GO; victim buyer required. Proceeding only if sender owns tokenId."
  exec bash ./run.sh --broadcast
else
  [[ -n "${RPC_URL:-}" ]] || { echo "ABORT: RPC_URL env var required" >&2; exit 2; }
  echo "DRY-RUN (default): no --broadcast passed."
  exec bash ./run.sh --dry-run
fi
