#!/usr/bin/env bash
# EX-77 guarded launcher: chain-id check, codehash/state preflight, dry-run default, confirm gate.
# VERDICT NO-GO at live state: pendingYieldAssets is below break-even; broadcast guard aborts.
set -euo pipefail
cd "$(dirname "$0")"

MODE="--dry-run"
if [ $# -gt 0 ]; then MODE="$1"; fi
case "$MODE" in --dry-run|--broadcast) ;; *) echo "Usage: $0 [--dry-run|--broadcast]" >&2; exit 2;; esac

RPC_URL="${RPC_URL:?ABORT: export RPC_URL (MegaETH mainnet chain id 4326; no key-bearing URL in files)}"
PUSD=0x4fd02a1A80923cE1D7E70A8719421431Ea286941
GAME=0xe237cbd7a4A758250b0906EBf2BaBa8CDd88B7C6
REWARD=0x30995ba1eFfEFd23d29d8D97410A0d4be080657b
AAVE=0x7e324AbC5De01d112AfC03a584966ff199741C28
ATOKEN=0x5dF82810CB4B8f3e0Da3c031cCc9208ee9cF9500

CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
if [ "$CHAIN_ID" != "4326" ]; then echo "ABORT: chain-id=$CHAIN_ID expected 4326 (MegaETH)" >&2; exit 1; fi
BLOCK="$(cast block-number --rpc-url "$RPC_URL")"

check_hash() {
  local label="$1" addr="$2" expected="$3" actual
  actual="$(cast keccak "$(cast code "$addr" --rpc-url "$RPC_URL")")"
  if [ "$actual" != "$expected" ]; then echo "ABORT: $label codehash mismatch actual=$actual expected=$expected" >&2; exit 1; fi
}
check_hash pUSD "$PUSD" 0xa2d0beb9416362a88ab1e42dc2a62ac5f6348650788737457ff4ea414a474be8
check_hash game "$GAME" 0xd5499df2236a74992542ac4211ed1e69d0f94e584594edbfbcc5822f0ccc2677
check_hash rewarder "$REWARD" 0xcc7d96d8e37da49868822bcef80ed228e531672e84efd499eb7f88d48e423559
check_hash aave "$AAVE" 0xd71f8762d173135aed83f08f16f3df6dfc320461c186fdb8dd1122afa4c4d0fc

PENDING="$(cast call "$PUSD" 'pendingYieldAssets()(uint256)' --rpc-url "$RPC_URL" | awk '{print $1}')"
ELIGIBLE="$(cast call "$PUSD" 'eligibleSupply()(uint256)' --rpc-url "$RPC_URL" | awk '{print $1}')"
LAST="$(cast call "$GAME" 'lastHarvest()(uint256)' --rpc-url "$RPC_URL" | awk '{print $1}')"
COOLDOWN="$(cast call "$GAME" 'harvestCooldown()(uint256)' --rpc-url "$RPC_URL" | awk '{print $1}')"
TS="$(cast block "$BLOCK" --field timestamp --rpc-url "$RPC_URL" | awk '{print $1}')"
LIQ="$(cast call 0xFAfDdbb3FC7688494971a79cc65DCa3EF82079E7 'balanceOf(address)(uint256)' "$ATOKEN" --rpc-url "$RPC_URL" | awk '{print $1}')"
PAUSED="$(cast call "$PUSD" 'isEffectivelyPaused()(bool)' --rpc-url "$RPC_URL" | awk '{print $1}')"
MIGRATING="$(cast call "$PUSD" 'migrationPending()(bool)' --rpc-url "$RPC_URL" | awk '{print $1}')"

echo "EX-77 preflight"
echo "  chain_id=4326 block=$BLOCK timestamp=$TS"
echo "  pUSD=$PUSD pendingYieldAssets=$PENDING eligibleSupply=$ELIGIBLE"
echo "  lastHarvest=$LAST cooldown=$COOLDOWN paused=$PAUSED migrationPending=$MIGRATING"
echo "  aave_usdm_liquidity=$LIQ"
echo "  economic guard: default MIN_PENDING_YIELD=13735000000000000000 (~13.735 pUSD flashloan break-even); MIN_NET_USDM=5"
echo "  NO-GO at current state: pending yield is ~3.47 pUSD, below flashloan break-even; any attack loses USDm."

if [ "$MODE" = "--dry-run" ]; then
  echo "  mode=DRY_RUN (no signing, no broadcast)"
  DRY_RUN=1 EX77_PREFLIGHT_ONLY=1 forge script script/Ex77Attack.s.sol:Ex77Attack --rpc-url "$RPC_URL" -vvv
  echo "DRY-RUN complete. No transaction broadcast. Guard would abort until pendingYieldAssets >= its threshold."
  exit 0
fi

# Broadcast-mode gates
if [ "${CONFIRM_BROADCAST:-}" != "YES_BROADCAST_EX77" ]; then
  echo "ABORT: broadcast requires CONFIRM_BROADCAST=YES_BROADCAST_EX77" >&2; exit 1
fi
: "${PRIVATE_KEY:?ABORT: export PRIVATE_KEY locally for broadcast (never store it in a file)}"
if [ "${ACKNOWLEDGE_NO_GO:-}" != "YES_I_UNDERSTAND_EX77_LIVE_NO_GO" ]; then
  echo "ABORT: live state is NO-GO; set ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_EX77_LIVE_NO_GO only after re-running preflight and confirming yield crossed guard threshold." >&2; exit 1
fi
SENDER="$(cast wallet address --private-key "$PRIVATE_KEY")"
BAL="$(cast balance --rpc-url "$RPC_URL" "$SENDER")"
echo "  broadcast sender=$SENDER eth_balance_wei=$BAL"
echo "  NOTE: MegaETH has no public mempool / no Flashbots; submit directly to the official/sequencer RPC."
DRY_RUN=0 EX77_PREFLIGHT_ONLY=0 forge script script/Ex77Attack.s.sol:Ex77Attack --rpc-url "$RPC_URL" --broadcast -vvv
echo "BROADCAST complete."
