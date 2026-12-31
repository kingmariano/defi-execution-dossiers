#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
: "${RPC_URL:?set RPC_URL}"
if [ "${1:-}" != "--broadcast" ] || [ "${CONFIRM_BROADCAST:-}" != "YES" ]; then
  echo "DRY-RUN default: no tx sent. Broadcast requires: CONFIRM_BROADCAST=YES PRIVATE_KEY=... ./submit.sh --broadcast"
  exec ./run.sh
fi
: "${PRIVATE_KEY:?set PRIVATE_KEY in env}"
CHAIN=$(cast chain-id --rpc-url "$RPC_URL")
if [ "$CHAIN" != "8453" ]; then echo "ABORT: Base chainId 8453 required, got $CHAIN" >&2; exit 3; fi
CODE=$(cast code 0x24aC999FF132B32c5b3956973b6213B0d07eB2C7 --rpc-url "$RPC_URL")
if [ "${#CODE}" -lt 100 ]; then echo "ABORT: Haiku router has no code" >&2; exit 4; fi
echo "Preflight OK: chain=8453 router=0x24aC...; submitting via forge script --broadcast (use private RPC in RPC_URL)."
exec ./run.sh --broadcast
