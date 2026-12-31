#!/usr/bin/env bash
# EX-14 guarded raw-call submitter. Default DRY-RUN (eth_call simulation only).
# Optional SIGNED_TX=/path/to/signed.rawtx -> cast publish after guards.
# Otherwise requires RPC_URL and PRIVATE_KEY in env. Never put keys in files/CLI args.
set -euo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MODE="${1:---dry-run}"
: "${RPC_URL:?set RPC_URL}"
PHASE="${PHASE:-BUY}"
CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
[ "$CHAIN_ID" = "1" ] || { echo "ABORT: chain id $CHAIN_ID != 1"; exit 3; }
LONG=0xA62142888ABa8370742bE823c1782D17A0389Da1
COST="$(cast call "$LONG" 'iWantXKeys(uint256)(uint256)' 1000000000000000000 --rpc-url "$RPC_URL" | awk '{print $1}')"
DATA_BUY="$(cast calldata 'buyXaddr(address,uint256)' 0x0000000000000000000000000000000000000000 1)"
DATA_WITHDRAW="$(cast calldata 'withdraw()')"
if [ "$PHASE" = "BUY" ]; then TO="$LONG"; DATA="$DATA_BUY"; VALUE="$COST"; else TO="$LONG"; DATA="$DATA_WITHDRAW"; VALUE="0"; fi
echo "preflight: to=$TO value=$VALUE data=$DATA"
if [ "$MODE" != "--broadcast" ]; then
  echo "DRY-RUN: simulating call with cast call/estimate (no tx sent)"
  cast estimate "$TO" --data "$DATA" --value "$VALUE" --rpc-url "$RPC_URL" >/dev/null || { echo "ABORT: simulation failed"; exit 6; }
  echo "Simulation OK (dry-run). Live net is ~\$1.34 < \$5 NO-GO."
  exit 0
fi
[ "${CONFIRM_EXECUTE:-}" = "yes" ] || { echo "ABORT: set CONFIRM_EXECUTE=yes"; exit 4; }
[ "${ACK_BELOW_5USD:-}" = "yes" ] || { echo "ABORT: set ACK_BELOW_5USD=yes (NO-GO sub-\$5 guard)"; exit 5; }
echo "NOTE: public mempool submission is front-runnable; prefer Flashbots Protect/MEV Blocker RPC in RPC_URL or run.sh."
if [ -n "${SIGNED_TX:-}" ]; then
  cast publish "$(cat "$SIGNED_TX")" --rpc-url "$RPC_URL"
else
  : "${PRIVATE_KEY:?set PRIVATE_KEY or SIGNED_TX}"
  cast send "$TO" --data "$DATA" --value "$VALUE" --private-key "$PRIVATE_KEY" --rpc-url "$RPC_URL"
fi
