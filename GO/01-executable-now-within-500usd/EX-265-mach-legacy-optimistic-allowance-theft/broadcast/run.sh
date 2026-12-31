#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CHAIN="${CHAIN:-base}"

case "$CHAIN" in
  base) SCRIPT="src/BaseSweep.s.sol:BaseSweep" ;;
  optimism) SCRIPT="src/OptimismSweep.s.sol:OptimismSweep" ;;
  arbitrum) SCRIPT="src/ArbitrumSweep.s.sol:ArbitrumSweep" ;;
  polygon) SCRIPT="src/PolygonSweep.s.sol:PolygonSweep" ;;
  selfdrain)
    SCRIPT="src/SelfDrain.s.sol:SelfDrain"
    : "${LEGACY_ADDRESS:?set LEGACY_ADDRESS}"
    : "${TOKEN_ADDRESS:?set TOKEN_ADDRESS}"
    : "${BUY_TOKEN_ADDRESS:?set BUY_TOKEN_ADDRESS}"
    : "${LZ_CID:?set LZ_CID}"
    : "${DRAIN_AMOUNT:?set DRAIN_AMOUNT}" ;;
  *) echo "unknown CHAIN=$CHAIN (expected base|optimism|arbitrum|polygon|selfdrain)" >&2; exit 2 ;;
esac
: "${RPC_URL:?set RPC_URL to a target-chain RPC endpoint}"

cd "$ROOT"
if [[ "${CONFIRM_BROADCAST:-}" == "YES" ]]; then
  : "${PRIVATE_KEY:?set PRIVATE_KEY in env before real broadcast}"
  echo "CONFIRM_BROADCAST=YES; broadcasting $CHAIN ($SCRIPT); keys read from env and never printed"
  forge script "$SCRIPT" --rpc-url "$RPC_URL" --broadcast -vvvv
else
  echo "DRY-RUN (default): simulating $CHAIN ($SCRIPT) against $RPC_URL; no tx will be sent."
  echo "Note: simulation requires the sender EOA to hold the listed working-capital tokens/approvals; without them it reverts at the funding step."
  forge script "$SCRIPT" --rpc-url "$RPC_URL" -vvvv
fi
