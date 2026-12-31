#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ "${CONFIRM_BROADCAST:-}" != "YES" || "${ACKNOWLEDGE_NO_GO:-}" != "YES" || "${1:-}" != "--broadcast" ]]; then
  echo "Refusing to broadcast. This dossier is NO-GO with negative net at current state. Re-run with --broadcast, CONFIRM_BROADCAST=YES and ACKNOWLEDGE_NO_GO=YES only if you intentionally accept the loss." >&2
  exit 2
fi
: "${RPC_URL:?set RPC_URL}"
: "${PRIVATE_KEY:?set PRIVATE_KEY}"
: "${MODE:-dust}"
echo "[broadcast] MODE=${MODE} (key read from env; not printed)"
forge script script/Run.s.sol:Run --rpc-url "$RPC_URL" --broadcast -vvv
