#!/usr/bin/env bash
# EX-361 Common Wealth carry double-payout — guarded wrapper.
# Default is READ-ONLY DRY-RUN preflight (no key read, no tx sent).
# Broadcast requires BOTH CONFIRM_BROADCAST=YES and ALLOW_NOGO_EX361=YES,
# PRIVATE_KEY env (must be a qualifying existing investor account), NO-GO:
# unprivileged third-party attacker realizable value $0; holder-only $199.16.
set -euo pipefail
cd "$(dirname "$0")"
RPC_URL="${RPC_URL:-https://base-rpc.publicnode.com}"
if [ "${1:-}" = "--broadcast" ]; then
  if [ "${CONFIRM_BROADCAST:-}" != "YES" ] || [ "${ALLOW_NOGO_EX361:-}" != "YES" ]; then
    echo "REFUSING: EX-361 is NO-GO (holder-only path, attacker value \$0). Broadcast requires CONFIRM_BROADCAST=YES AND ALLOW_NOGO_EX361=YES." >&2
    exit 2
  fi
  : "${PRIVATE_KEY:?set PRIVATE_KEY in env; never write it to a file}"
  CHAIN=$(cast chain-id --rpc-url "$RPC_URL")
  [ "$CHAIN" = "8453" ] || { echo "ABORT: chain $CHAIN != 8453 Base" >&2; exit 3; }
  echo "BROADCAST MODE (NO-GO acknowledged, stage=${STAGE:-both}) — no key will be printed"
  exec forge script script/CommonWealthCarry.s.sol:CommonWealthCarry --rpc-url "$RPC_URL" --broadcast -vvvv
fi
echo "DRY-RUN (default): read-only preflight simulation only (no key read, no tx sent)"
exec forge script script/CommonWealthCarry.s.sol:CommonWealthCarry --rpc-url "$RPC_URL" -vvvv
