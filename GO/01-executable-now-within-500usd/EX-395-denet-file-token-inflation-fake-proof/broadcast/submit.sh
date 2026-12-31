#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
: "${RPC_URL:?export RPC_URL}"
: "${PRIVATE_KEY:?export PRIVATE_KEY}"
if [[ "${CONFIRM_BROADCAST:-NO}" != "YES" ]]; then
  echo "Refusing to broadcast: set CONFIRM_BROADCAST=YES after ./run.sh dry-run passes" >&2
  exit 2
fi
# Use the Polygon official Private Mempool endpoint or a trusted private RPC as PRIVATE_RPC_URL.
# bloXroute alternative: submit every signed raw tx through polygon_private_tx (see README).
SUBMIT_RPC="${PRIVATE_RPC_URL:-$RPC_URL}"
echo "[prepare] regenerating proof constants; execute immediately"
python3 prepare.py
forge script script/Exploit.s.sol:ExploitScript --rpc-url "$SUBMIT_RPC" --broadcast -vvvv
