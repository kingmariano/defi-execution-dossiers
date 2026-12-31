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
if [ "$CHAIN" != "369" ]; then echo "ABORT: PulseChain chainId 369 required, got $CHAIN" >&2; exit 3; fi
CODE=$(cast code 0x61BAc6bad7c863A4C10f85950fAc7Dc2A7C51eEF --rpc-url "$RPC_URL")
if [ "${#CODE}" -lt 100 ]; then echo "ABORT: EmitZap has no code" >&2; exit 4; fi
WETH_BAL=$(cast call 0x02DcdD04e3F455D838cd1249292C58f3B79e3C3C "balanceOf(address)(uint256)" 0x61BAc6bad7c863A4C10f85950fAc7Dc2A7C51eEF --rpc-url "$RPC_URL" | awk '{print $1}')
if [ "${WETH_BAL:-0}" -lt 14568000000000000 ]; then echo "ABORT: Zap WETH balance changed ($WETH_BAL)" >&2; exit 5; fi
echo "Preflight OK: chain=369 EmitZap code present, Zap WETH $WETH_BAL; submitting via forge script --broadcast (use private RPC in RPC_URL)."
exec ./run.sh --broadcast
