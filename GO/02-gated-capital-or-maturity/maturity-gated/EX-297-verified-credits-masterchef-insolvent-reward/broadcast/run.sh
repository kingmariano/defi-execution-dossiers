#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
: "${RPC_URL:?set RPC_URL (Kava EVM RPC endpoint; do not commit it)}"
: "${PRIVATE_KEY:?set PRIVATE_KEY (owner key; never printed)}"
: "${PHASE:?set PHASE=deploy|seed|harvest}"

if [[ "${1:-}" == "--broadcast" ]]; then
  exec ./submit.sh --broadcast
fi

echo "[dry-run] simulating PHASE=${PHASE}; no transaction will be sent"
forge script script/Run.s.sol:Run --rpc-url "$RPC_URL" --legacy -vvvv
