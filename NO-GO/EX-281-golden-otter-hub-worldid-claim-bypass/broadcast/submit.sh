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
if [ "$CHAIN" != "480" ]; then echo "ABORT: World Chain chainId 480 required, got $CHAIN" >&2; exit 3; fi
CODE=$(cast code 0xE970563e587fD975E38260df145EedA0fFa3341B --rpc-url "$RPC_URL")
if [ "${#CODE}" -lt 100 ]; then echo "ABORT: DAILY contract has no code" >&2; exit 4; fi
MINTED=$(cast call 0xE970563e587fD975E38260df145EedA0fFa3341B "0x0d5c4430()(uint256)" --rpc-url "$RPC_URL" 2>/dev/null | awk '{print $1}' || echo 0)
echo "Preflight OK: chain=480 DAILY code present, dailyMintedRaw=${MINTED:-?}; WARNING NO-GO: net negative after gas/L1."
exec ./run.sh --broadcast
