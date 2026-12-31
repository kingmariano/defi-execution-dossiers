#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ "${CONFIRM_BROADCAST:-}" != "YES" || "${1:-}" != "--broadcast" ]]; then
  echo "Refusing to broadcast. Re-run with --broadcast and CONFIRM_BROADCAST=YES only after reviewing the dry-run and REPORT.md." >&2
  exit 2
fi
: "${RPC_URL:?set RPC_URL}"
: "${PRIVATE_KEY:?set PRIVATE_KEY}"
: "${PHASE:?set PHASE=deploy|seed|harvest}"
echo "[broadcast] PHASE=${PHASE} (key read from env; not printed)"
forge script script/Run.s.sol:Run --rpc-url "$RPC_URL" --legacy --broadcast -vvv
