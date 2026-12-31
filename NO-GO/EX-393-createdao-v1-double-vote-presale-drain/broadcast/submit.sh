#!/usr/bin/env bash
# Guarded phase-2 runner. Phase 1 = run.sh. Phase 2 requires explicit env IDs and CONFIRM_BROADCAST=1.
set -euo pipefail
cd "$(dirname "$0")"
if [[ "${CONFIRM_BROADCAST:-0}" != "1" ]]; then
  echo "REFUSED: set CONFIRM_BROADCAST=1 explicitly; set PROPOSAL_ID_1/PROPOSAL_ID_2 from phase 1 logs." >&2
  exit 2
fi
: "${PRIVATE_KEY:?PRIVATE_KEY env var required}"
: "${RPC_URL:?RPC_URL env var required}"
: "${PROPOSAL_ID_1:?PROPOSAL_ID_1 env var required}"
: "${PROPOSAL_ID_2:?PROPOSAL_ID_2 env var required}"
EXEC_RPC="${PRIVATE_RPC_URL:-$RPC_URL}"
forge script ExecuteProposals.s.sol:ExecuteProposals --rpc-url "$EXEC_RPC" --broadcast -vvvv
