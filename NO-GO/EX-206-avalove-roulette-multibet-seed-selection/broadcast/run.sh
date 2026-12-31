#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
RPC_URL="${RPC_URL:-https://api.avax.network/ext/bc/C/rpc}"
export RPC_URL
echo "[EX-206] DRY-RUN / read-only preflight (no --broadcast). Avalanche C-Chain 43114."
echo "[EX-206] NO-GO: cUSD exit capped at 1.701184 USDC; max lucky round net ~\$0.75 (<\$5); EV negative."
forge script script/Preflight.s.sol:Preflight --rpc-url "$RPC_URL" -vvvv
