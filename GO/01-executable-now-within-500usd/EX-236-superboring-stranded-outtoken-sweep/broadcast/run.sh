#!/usr/bin/env bash
# EX-236 SuperBoring TOREX stranded ETHx sweep — Base (chain id 8453).
# Default: dry-run simulation at pinned block 77013600 (no broadcast, no real key).
# Broadcast requires: --broadcast, CONFIRM_BROADCAST=YES_SWEEP_EX236, RPC_URL, PRIVATE_KEY.
set -euo pipefail
cd "$(dirname "$0")"

MODE="${1:---dry-run}"
if [[ "$MODE" != "--dry-run" && "$MODE" != "--broadcast" ]]; then
  echo "Usage: $0 [--dry-run|--broadcast]" >&2
  exit 2
fi

TOREX=0xfDF3e44Ca7fE2006C3b5c20CF8fcf5C556dC19be
OUT_POOL=0x818fFED19191CB7d0514601E8293E7839B165B61
ETHX=0x46fd5cfB4c12D87acD3a13e92BAa53240C661D93
EXPECTED_CODEHASH=0xdf4d509babc2ea73f92e15636c87dad024a50fa5dd3cf350ad0b58e5c93397df
PIN_BLOCK="${PIN_BLOCK:-77013600}"

abort(){ echo "ABORT: $*" >&2; exit 1; }

if [[ "$MODE" == "--dry-run" ]]; then
  RPC_URL="${RPC_URL:-https://mainnet.base.org}"
else
  : "${RPC_URL:?set RPC_URL to a Base mainnet RPC}"
fi

CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
[[ "$CHAIN_ID" == "8453" ]] || abort "chain id $CHAIN_ID != 8453 (Base)"

if [[ "$MODE" == "--dry-run" ]]; then
  BLOCK_ARGS=(--block "$PIN_BLOCK")
else
  BLOCK_ARGS=()
fi

CODEHASH="$(cast keccak "$(cast code "$TOREX" --rpc-url "$RPC_URL" "${BLOCK_ARGS[@]}")")"
[[ "$CODEHASH" == "$EXPECTED_CODEHASH" ]] || abort "TOREX codehash $CODEHASH != $EXPECTED_CODEHASH"

ETHX_BAL="$(cast call "$ETHX" 'balanceOf(address)(uint256)' "$TOREX" --rpc-url "$RPC_URL" "${BLOCK_ARGS[@]}" | awk '{print $1}')"
UNITS="$(cast call "$OUT_POOL" 'getTotalUnits()(uint128)' --rpc-url "$RPC_URL" "${BLOCK_ARGS[@]}" | awk '{print $1}')"
DURATION="$(cast call "$TOREX" 'getLiquidityEstimations()(uint256,uint256,uint256,uint256)' --rpc-url "$RPC_URL" "${BLOCK_ARGS[@]}" | awk 'NR==3{print $1}')"
echo "EX-236 preflight chain=$CHAIN_ID block=${PIN_BLOCK} TOREX=$TOREX codehash=$CODEHASH"
echo "TOREX_ETHx_balance_wei=$ETHX_BAL pool_totalUnits=$UNITS durationSinceLastLME=$DURATION"
[[ "$ETHX_BAL" -ge 15000000000000000 ]] || abort "TOREX ETHx balance below 0.015 ETHx (already swept?)"
[[ "$UNITS" == "0" ]] || abort "outTokenDistributionPool totalUnits != 0 (already has units)"
[[ "$DURATION" != "0" ]] || abort "same-block LME guard active (durationSinceLastLME == 0); retry next block"

if [[ "$MODE" == "--dry-run" ]]; then
  echo "=== EX-236 DRY RUN: simulation only, no transaction broadcast ==="
  # Dummy dry-run signer derived at runtime; never a real funded key.
  PRIVATE_KEY="${PRIVATE_KEY:-$(printf '0x%064x' 31337)}"
  export PRIVATE_KEY
  DRY_RUN=true RPC_URL="$RPC_URL" SWEEP_VALUE_WEI=1000000000 \
    forge script script/EX236Sweep.s.sol:EX236Sweep \
    --fork-url "$RPC_URL" --fork-block-number "$PIN_BLOCK" -vv
  echo "=== EX-236 DRY RUN COMPLETE: no transaction signed or broadcast ==="
  exit 0
fi

[[ "${CONFIRM_BROADCAST:-}" == "YES_SWEEP_EX236" ]] || abort "set CONFIRM_BROADCAST=YES_SWEEP_EX236 to authorize broadcast"
[[ -n "${PRIVATE_KEY:-}" ]] || abort "PRIVATE_KEY env required for broadcast (never put it in a file)"
BROADCAST_RPC_URL="${BROADCAST_RPC_URL:-$RPC_URL}"
BCHAIN="$(cast chain-id --rpc-url "$BROADCAST_RPC_URL")"
[[ "$BCHAIN" == "8453" ]] || abort "broadcast RPC chain id $BCHAIN != 8453"

echo "=== EX-236 BROADCAST: deploying SuperBoringSweeper then sweeping TOREX (GO: expected net ~\$23.5) ==="
DRY_RUN=false RPC_URL="$RPC_URL" SWEEP_VALUE_WEI="${SWEEP_VALUE_WEI:-1000000000}" \
  forge script script/EX236Sweep.s.sol:EX236Sweep \
  --rpc-url "$BROADCAST_RPC_URL" --broadcast -vvvv
echo "Broadcast submitted. Verify TOREX ETHx balance dropped to ~47075034900 wei and beneficiary ETH increased."
