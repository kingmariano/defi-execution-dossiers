#!/usr/bin/env bash
# Guarded broadcast launcher. Refuses unless CONFIRM_BROADCAST=YES and env vars are set.
set -euo pipefail
cd "$(dirname "$0")"
if [ "${CONFIRM_BROADCAST:-}" != "YES" ]; then
  echo "REFUSED: set CONFIRM_BROADCAST=YES only after reviewing the dry-run and funds." >&2
  exit 1
fi
: "${PRIVATE_KEY:?export PRIVATE_KEY (never stored in files)}"
: "${RPC_URL:?export RPC_URL (Ethereum mainnet RPC)}"
RPC_USE="${PRIVATE_RPC_URL:-$RPC_URL}"
echo "Broadcasting DeHive sweep via ${PRIVATE_RPC_URL:+private RPC}${PRIVATE_RPC_URL:-public/env RPC}"
forge script script/DeHiveSweep.s.sol --rpc-url "$RPC_USE" --broadcast --slow -vvvv
