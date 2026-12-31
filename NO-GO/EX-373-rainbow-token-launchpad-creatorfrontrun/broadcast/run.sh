#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
RPC_URL="${RPC_URL:-https://base-rpc.publicnode.com}"
export RPC_URL
FACTORY="0x48033c4a1c834AA1aEf91ef6FBfa8fD68fb54229"
WETH="0x4200000000000000000000000000000000000006"
CONFIRM="YES_I_UNDERSTAND_EX373_NO_GO"

echo "== EX-373 Rainbow Token Launchpad (Base) — NO-GO package (dry-run default) =="
CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
[[ "$CHAIN_ID" == "8453" ]] || { echo "ABORT: chain id $CHAIN_ID != 8453"; exit 1; }
CODE="$(cast code "$FACTORY" --rpc-url "$RPC_URL")"
SIZE=$(( (${#CODE} - 2) / 2 ))
HASH="$(cast keccak "$CODE")"
[[ "$SIZE" == "19991" ]] || { echo "ABORT: factory size $SIZE != 19991"; exit 1; }
[[ "${HASH,,}" == "0x27d7da3e3bb7aa7bc2e6b86adfcaa8c6517b1cbbf40e6f3bb7ecd7f69f6e0a8b" ]] || { echo "ABORT: factory codehash changed: $HASH"; exit 1; }
OWNER="$(cast call "$FACTORY" 'owner()(address)' --rpc-url "$RPC_URL" | tr -d '\n')"
[[ "${OWNER,,}" == "0xe4aeb08ccef4b9740289d752f3677c59d7536e65" ]] || { echo "ABORT: owner changed: $OWNER"; exit 1; }
POOL_FEE="$(cast call "$FACTORY" 'POOL_FEE()(uint24)' --rpc-url "$RPC_URL" | awk '{print $1}')"
[[ "$POOL_FEE" == "10000" ]] || { echo "ABORT: POOL_FEE changed: $POOL_FEE"; exit 1; }
TICK="$(cast call "$FACTORY" 'TICK_SPACING()(int24)' --rpc-url "$RPC_URL" | awk '{print $1}')"
[[ "$TICK" == "200" ]] || { echo "ABORT: TICK_SPACING changed: $TICK"; exit 1; }
WETHBAL="$(cast call "$WETH" 'balanceOf(address)(uint256)' "$FACTORY" --rpc-url "$RPC_URL" | awk '{print $1}')"
echo "Preflight OK: chain=8453 factory=$FACTORY size=$SIZE codehash=$HASH owner=$OWNER POOL_FEE=$POOL_FEE TICK=$TICK"
echo "Factory WETH balance=$WETHBAL wei (owner/creator-claimable only; not attacker-extractable)"
echo "NOTE: latest RainbowSuperTokenCreated event was 2025-10-13 (block 36783927); no launches for ~14.5 months; no public Base pending mempool. NO-GO."

if [[ "${CONFIRM_BROADCAST:-}" == "$CONFIRM" ]]; then
  [[ -n "${PRIVATE_KEY:-}" ]] || { echo "ABORT: PRIVATE_KEY env var required for broadcast"; exit 2; }
  echo "WARNING: explicit broadcast armed. This path only makes sense with an observed victim pending launch and explicit victim params."
  forge script script/RainbowFrontrun.s.sol:RainbowFrontrun --rpc-url "$RPC_URL" --broadcast -vvvv
else
  echo "DRY-RUN mode (default): running preflight simulation only; no transaction will be sent."
  forge script script/RainbowFrontrun.s.sol:RainbowFrontrun --rpc-url "$RPC_URL" -vvvv
fi
