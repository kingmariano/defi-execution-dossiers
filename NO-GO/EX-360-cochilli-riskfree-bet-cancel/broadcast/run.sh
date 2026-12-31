#!/usr/bin/env bash
# EX-360 CoChilli paired-bet selective-cancel — guarded wrapper.
# Default is READ-ONLY DRY-RUN preflight (no key read, no tx sent).
# Broadcast requires BOTH CONFIRM_BROADCAST=YES and ALLOW_NOGO_EX360=YES,
# PRIVATE_KEY env, and STAGE=place|execute|cancel. NO-GO: max net ~ $0.89 (<$5).
set -euo pipefail
cd "$(dirname "$0")"
RPC_URL="${RPC_URL:-https://base-rpc.publicnode.com}"
if [ "${1:-}" = "--broadcast" ]; then
  if [ "${CONFIRM_BROADCAST:-}" != "YES" ] || [ "${ALLOW_NOGO_EX360:-}" != "YES" ]; then
    echo "REFUSING: EX-360 is NO-GO (max net <\$5). Broadcast requires CONFIRM_BROADCAST=YES AND ALLOW_NOGO_EX360=YES." >&2
    exit 2
  fi
  : "${PRIVATE_KEY:?set PRIVATE_KEY in env; never write it to a file}"
  : "${STAGE:?set STAGE=place|execute|cancel (multi-day flow)}"
  CHAIN=$(cast chain-id --rpc-url "$RPC_URL")
  [ "$CHAIN" = "8453" ] || { echo "ABORT: chain $CHAIN != 8453 Base" >&2; exit 3; }
  echo "BROADCAST MODE (NO-GO acknowledged, stage=$STAGE) — no key will be printed"
  exec forge script script/CochilliRiskFree.s.sol:CochilliRiskFree --rpc-url "$RPC_URL" --broadcast -vvvv
fi
echo "DRY-RUN (default): read-only preflight simulation only (no key read, no tx sent)"
exec forge script script/CochilliRiskFree.s.sol:CochilliRiskFree --rpc-url "$RPC_URL" -vvvv
