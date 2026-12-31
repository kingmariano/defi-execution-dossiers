#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

RPC_URL="${RPC_URL:-https://mainnet.gateway.tenderly.co}"
export RPC_URL
CONFIRM="YES_I_UNDERSTAND_EX248_NO_GO"
MODE="${EX248_MODE:-PREFLIGHT}"

echo "== EX-248 legacy Ribbon/Aevo Gamma USDC residual (NO-GO; dry-run default) =="
CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
if [[ "$CHAIN_ID" != "1" ]]; then echo "ABORT: chain id $CHAIN_ID != 1"; exit 1; fi
MP="0x3c212A044760DE5a529B3Ba59363ddeCcc2210bE"
USDC="0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48"
STORED="$(cast call "$MP" 'getStoredBalance(address)(uint256)' "$USDC" --rpc-url "$RPC_URL" | awk '{print $1}')"
ACTUAL="$(cast call "$USDC" 'balanceOf(address)(uint256)' "$MP" --rpc-url "$RPC_URL" | awk '{print $1}')"
PAUSED="$(cast call 0x4bec71A4Ac41eE9761440F6921DD17bA1C1213B1 'systemFullyPaused()(bool)' --rpc-url "$RPC_URL" | tr -d '\n')"
WBTC_PRICER="$(cast call 0xb5711dAeC960c9487d95bA327c570a7cCE4982c0 'getPricer(address)(address)' 0x2260FAC5E5542a773Aa44fBCfeDf7C193bc2C599 --rpc-url "$RPC_URL" | tr -d '\n')"
echo "Preflight: chain=1 storedUSDC=$STORED actualUSDC=$ACTUAL fullyPaused=$PAUSED WBTCpricer=$WBTC_PRICER"
echo "Live max gross = 0.847765 USDC (< \$5); NO-GO guard in helper requires stored >= 5,000,000 units."

if [[ -n "${CONFIRM_BROADCAST:-}" ]]; then
  if [[ "${CONFIRM_BROADCAST}" != "$CONFIRM" ]]; then echo "ABORT: wrong CONFIRM_BROADCAST"; exit 2; fi
  if [[ -z "${PRIVATE_KEY:-}" ]]; then echo "ABORT: PRIVATE_KEY env var required for broadcast"; exit 2; fi
  echo "BROADCAST mode requested: EX248_MODE=$MODE (NO-GO; SETUP is expected to revert on current state)"
  EX248_MODE="$MODE" forge script script/AevoDrainScript.s.sol:AevoDrainScript --rpc-url "$RPC_URL" --broadcast -vvv
else
  echo "DRY-RUN mode (default). No key read, no tx. Running read-only preflight script."
  EX248_MODE=PREFLIGHT forge script script/AevoDrainScript.s.sol:AevoDrainScript --rpc-url "$RPC_URL" -vv
  echo "To attempt guarded broadcast after state change: CONFIRM_BROADCAST=$CONFIRM PRIVATE_KEY=<env> EX248_MODE=SETUP bash submit.sh"
fi
