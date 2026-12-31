#!/usr/bin/env bash
# Explicit private-mempool / guarded submission helper. Refuses to run without CONFIRM_BROADCAST=1.
set -euo pipefail
cd "$(dirname "$0")"
if [[ "${CONFIRM_BROADCAST:-0}" != "1" ]]; then
  echo "REFUSED: set CONFIRM_BROADCAST=1 explicitly to submit. This package is NO-GO at current state." >&2
  exit 2
fi
: "${PRIVATE_KEY:?PRIVATE_KEY env var required}"
: "${VICTIM_CALLDATA:?VICTIM_CALLDATA env var required}"
: "${RPC_URL:?RPC_URL env var required}"
# Optional private/sequencer RPC: set PRIVATE_RPC_URL to a protected endpoint if available.
EXEC_RPC="${PRIVATE_RPC_URL:-$RPC_URL}"
echo "[GUARD] submitting via configured RPC (env name only)"
forge script FrontRunWithdraw.s.sol:FrontRunWithdraw --rpc-url "$EXEC_RPC" --broadcast -vvvv
