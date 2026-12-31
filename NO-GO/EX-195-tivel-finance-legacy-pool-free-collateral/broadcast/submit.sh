#!/usr/bin/env bash
# EX-195 alternate guarded entry point. Default is read-only preflight/dry-run.
# Broadcast requires explicit --broadcast AND CONFIRM_EXECUTE=yes AND ACK_BELOW_5USD=yes.
set -euo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MODE="${1:---dry-run}"
: "${RPC_URL:?set RPC_URL}"
: "${PRIVATE_KEY:?set PRIVATE_KEY in env}"
POOL=0x761b63F5800B2C1254021E99F3d0193710430048
USDC=0x3355df6D4c9C3035724Fd0e3914dE96A5a83aaf4
CHAIN="$(cast chain-id --rpc-url "$RPC_URL")"
[[ "$CHAIN" == "324" ]] || { echo "ABORT: chain $CHAIN != 324"; exit 3; }
BAL="$(cast call "$USDC" "balanceOf(address)(uint256)" "$POOL" --rpc-url "$RPC_URL" | awk '{print $1}')"
AV="$(cast call "$POOL" "availableLiquidity()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')"
echo "preflight: chain=324 pool_usdc_balance=$BAL availableLiquidity=$AV expected_gross_raw=915794"
if [[ "$BAL" != "1001897" || "$AV" != "1000000" ]]; then echo "ABORT: live state changed"; exit 4; fi
if [[ "$MODE" == "--broadcast" ]]; then
  [[ "${CONFIRM_EXECUTE:-}" == "yes" ]] || { echo "ABORT: set CONFIRM_EXECUTE=yes"; exit 5; }
  [[ "${ACK_BELOW_5USD:-}" == "yes" ]] || { echo "ABORT: set ACK_BELOW_5USD=yes"; exit 6; }
  exec "$DIR/run.sh" --broadcast
else
  echo "DRY-RUN: unsigned calldata templates are in unsigned_tx.json; run ./run.sh --dry-run for full simulation. No tx sent."
fi
