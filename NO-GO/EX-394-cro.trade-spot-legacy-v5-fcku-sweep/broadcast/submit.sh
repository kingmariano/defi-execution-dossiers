#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
: "${RPC_URL:?export RPC_URL}"
: "${PRIVATE_KEY:?export PRIVATE_KEY}"
if [[ "${CONFIRM_BROADCAST:-NO}" != "YES" ]]; then
  echo "Refusing to broadcast: set CONFIRM_BROADCAST=YES after a passing dry-run (./run.sh)" >&2
  exit 2
fi
# Optional private submission: export PRIVATE_RPC_URL to a private/validator RPC endpoint.
SUBMIT_RPC="${PRIVATE_RPC_URL:-$RPC_URL}"
forge script script/Exploit.s.sol:ExploitScript --rpc-url "$SUBMIT_RPC" --broadcast -vvvv
