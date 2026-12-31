#!/usr/bin/env bash
# EX-196 alternate guarded entry point. Default is read-only preflight/dry-run.
# Broadcast requires explicit --broadcast AND CONFIRM_EXECUTE=yes AND ACK_BELOW_5USD=yes.
set -euo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MODE="${1:---dry-run}"
: "${RPC_URL:?set RPC_URL}"
: "${PRIVATE_KEY:?set PRIVATE_KEY in env}"
CHAIN="$(cast chain-id --rpc-url "$RPC_URL")"
if [[ "$CHAIN" != "361" && "$CHAIN" != "2222" ]]; then echo "ABORT: chain $CHAIN not 361/2222"; exit 3; fi
if [[ "$CHAIN" == "361" ]]; then SWAP=0x6E4c614da85DD861E08f84706742239dBA892Df1; else SWAP=0x61F91266F6abEA61447E00EB781A3c38a3D1b925; fi
BAL="$(cast balance "$SWAP" --rpc-url "$RPC_URL")"
CHARGE="$(cast call "$SWAP" "getTxCharge()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')"
echo "preflight: chain=$CHAIN swap=$SWAP balanceWei=$BAL txChargeWei=$CHARGE"
if [[ "$MODE" == "--broadcast" ]]; then
  [[ "${CONFIRM_EXECUTE:-}" == "yes" ]] || { echo "ABORT: set CONFIRM_EXECUTE=yes"; exit 5; }
  [[ "${ACK_BELOW_5USD:-}" == "yes" ]] || { echo "ABORT: set ACK_BELOW_5USD=yes"; exit 6; }
  exec "$DIR/run.sh" --broadcast
else
  echo "DRY-RUN: unsigned calldata templates are in unsigned_tx.json; run ./run.sh --dry-run for full simulation. No tx sent."
fi
