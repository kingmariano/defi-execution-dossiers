#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

RPC_URL="${RPC_URL:-https://avalanche-c-chain.publicnode.com}"
export RPC_URL
CONFIRM="YES_I_UNDERSTAND_EX249_GO_MATURITY_GATED"
MODE="${EX249_MODE:-PREFLIGHT}"

echo "== EX-249 Arable Protocol combined pool0+pool2 JIT capture (GO maturity_gated; dry-run default) =="
CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
if [[ "$CHAIN_ID" != "43114" ]]; then echo "ABORT: chain id $CHAIN_ID != 43114"; exit 1; fi
VESTING="0xad1cDD8Fd63d21B39967222c9169735A7f5656CB"
FARMING="0x598EBAC38cF211749b1277c9a34d217226A476Af"
ROOT="0x842C14962E09FeA54eC9E320a8beE90aD8B32316"
ACRE="0x00EE200Df31b869a321B10400Da10b561F3ee60d"
PAUSED_V="$(cast call "$VESTING" 'paused()(bool)' --rpc-url "$RPC_URL" | tr -d '\n')"
PAUSED_F="$(cast call "$FARMING" 'paused()(bool)' --rpc-url "$RPC_URL" | tr -d '\n')"
DIST="$(cast call "$FARMING" 'getTotalDistributableRewards()(uint256)' --rpc-url "$RPC_URL" | awk '{print $1}')"
BAL="$(cast call "$ACRE" 'balanceOf(address)(uint256)' "$VESTING" --rpc-url "$RPC_URL" | awk '{print $1}')"
echo "Preflight: chain=43114 vestingPaused=$PAUSED_V farmingPaused=$PAUSED_F farmingDistributable=$DIST vestingACRE=$BAL"
if [[ "$PAUSED_V" != "false" || "$PAUSED_F" != "false" || "$DIST" != "0" ]]; then
  echo "ABORT: preflight state changed (paused or Farming pending rewards != 0)"; exit 1
fi
echo "Plan: 448 USDC -> Across -> Paraswap WAVAX -> combined attack; 14-day LP lock; expected net ~\$8.68 (range \$8.68-\$9.83; see ../REPORT.md)."

if [[ -n "${CONFIRM_BROADCAST:-}" ]]; then
  if [[ "${CONFIRM_BROADCAST}" != "$CONFIRM" ]]; then echo "ABORT: wrong CONFIRM_BROADCAST"; exit 2; fi
  if [[ -z "${PRIVATE_KEY:-}" ]]; then echo "ABORT: PRIVATE_KEY env var required for broadcast"; exit 2; fi
  echo "BROADCAST mode requested: EX249_MODE=$MODE"
  EX249_MODE="$MODE" forge script script/ArableJitScript.s.sol:ArableJitScript --rpc-url "$RPC_URL" --broadcast -vvv
else
  echo "DRY-RUN mode (default). No key read, no tx. Running read-only preflight script."
  EX249_MODE=PREFLIGHT forge script script/ArableJitScript.s.sol:ArableJitScript --rpc-url "$RPC_URL" -vv
  echo "To broadcast after review: CONFIRM_BROADCAST=$CONFIRM PRIVATE_KEY=<env> EX249_MODE=ATTACK bash submit.sh"
  echo "After 14 days: CONFIRM_BROADCAST=$CONFIRM PRIVATE_KEY=<env> EX249_MODE=EXIT ARABLE_JIT=<helper> bash submit.sh"
fi
