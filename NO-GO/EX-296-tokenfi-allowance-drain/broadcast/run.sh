#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
: "${RPC_URL:?set RPC_URL (BSC RPC endpoint; do not commit it)}"
: "${PRIVATE_KEY:?set PRIVATE_KEY (caller key; never printed)}"
MODE="${MODE:-dust}"
export MODE
if [[ "${1:-}" == "--broadcast" ]]; then
  exec ./submit.sh --broadcast
fi
echo "[dry-run] MODE=${MODE}; no transaction will be sent (expected NO-GO net <= 0)"
forge script script/Run.s.sol:Run --rpc-url "$RPC_URL" -vvvv
