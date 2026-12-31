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
if [ "$CHAIN" != "137" ] && [ "$CHAIN" != "8453" ]; then echo "ABORT: unsupported chain $CHAIN" >&2; exit 3; fi
if [ "$CHAIN" = "137" ]; then ROUTER=0x00d257E6B67370F4CfF49fE25d6c1A2e3DA452f6; else ROUTER=0x94583743e729377367ccF6B7cC5a973A62be9e99; fi
CODE=$(cast code "$ROUTER" --rpc-url "$RPC_URL")
if [ "${#CODE}" -lt 100 ]; then echo "ABORT: router has no code on this chain" >&2; exit 4; fi
echo "Preflight OK: chain=$CHAIN router=$ROUTER. Submitting via forge script --broadcast (use private RPC in RPC_URL)."
exec ./run.sh --broadcast
