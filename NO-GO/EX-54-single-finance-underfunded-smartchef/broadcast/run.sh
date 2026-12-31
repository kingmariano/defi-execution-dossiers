#!/usr/bin/env bash
# EX-54 — Single Finance legacy SmartChef p40 (Cronos mainnet, chain id 25).
# GUARDED launcher: preflight + dry-run default + chain-id/codehash/state checks + confirm gate.
# VERDICT: NO-GO (24.5-day maturity lock + ~50% AMM price pump / arbitrage loss risk dominates;
# fork gross profit ~$7.84 on 490 USDC is only valid if pair reserves stay frozen for 24.5 days).
# Package is complete/guarded so the path can be simulated or knowingly executed. Never store keys.
set -euo pipefail
cd "$(dirname "$0")"

MODE="${1:---dry-run}"
if [[ "$MODE" != "--dry-run" && "$MODE" != "--broadcast-enter" && "$MODE" != "--broadcast-exit" ]]; then
  echo "Usage: $0 [--dry-run|--broadcast-enter|--broadcast-exit]" >&2
  exit 2
fi

POOL="0xc3c0E4CD5aA51090bd73cC07E6ecC48Aca6d8c68"
SINGLE="0x0804702a4E749d39A35FDe73d1DF0B1f1D6b8347"
USDC_B="0xc21223249CA28397B4B6541dfFaEcC539BfF0c59"
USDC_N="0x3D7F2C478aAfdB65542BCB44bCeeC05849999d2D"
PAIR="0x0fBAB8A90CAC61b481530AAd3a64fE17B322C25d"
ROUTER="0x145863Eb42Cf62847A6Ca784e6416C1682b1b2Ae"
V3ROUTER="0x88d6757C6303f94B11Bfd23087383e871B938780"
H_POOL="0x185f1acc365d2b0f10db71e16f12c0b571c1ae57080710659dbb70466f006f2c"
H_SINGLE="0x6324e2fdb2a97a57782028a9db1f2e5367368dcb74222ccaa56c7bc40ddfcfd1"
H_USDCB="0x9fb5af1ac7b354e43094f0a361b6e27174341ecf12ff6d2b0c867c98a1c4bbed"
H_USDCN="0x7d3eac57622f934a85c63ee022dad16332aa38cc0cfa4533a2b0e15d8023b4ae"
H_PAIR="0xa78ae8af1edafe56d33fe0958fa6a5537dd78d28227a44082feccb45a4fe3810"
H_ROUTER="0xacd1b2b35634bd376bef6f6e60f9ee9f44f4034ba98a5317a6559899d9271eb6"
H_V3="0x70032e2fddf8e1430d99ed72e77b475a2794c5030edff2792fcc447e894854e0"
PIN_BLOCK="${PIN_BLOCK:-113361692}"
BONUS_END=118192000
EXPECTED_STAKED=25817185389679556822926061
EXPECTED_RPB=239463000000000000
EXPECTED_PAIR_R0=101610290508716345008850500
EXPECTED_PAIR_R1=2183464049

: "${RPC_URL:?set RPC_URL to a full Cronos mainnet read RPC (chain id 25); env only}"
export FOUNDRY_OUT="${FOUNDRY_OUT:-/tmp/ex54_out}"
export FOUNDRY_CACHE_PATH="${FOUNDRY_CACHE_PATH:-/tmp/ex54_cache}"

check_hash() {
  local addr="$1" expected="$2" name="$3" got
  got=$(cast keccak "$(cast code "$addr" --rpc-url "$RPC_URL")")
  [[ "$got" == "$expected" ]] || { echo "ABORT: $name codehash changed: $got != $expected" >&2; exit 1; }
  echo "  codehash_ok $name $addr $got"
}

preflight() {
  echo "== EX-54 Single Finance preflight (read-only) =="
  local chain head head_ts now age
  chain=$(cast chain-id --rpc-url "$RPC_URL")
  [[ "$chain" == "25" ]] || { echo "ABORT: chain id=$chain expected 25 (Cronos)" >&2; exit 1; }
  head=$(cast block-number --rpc-url "$RPC_URL")
  head_ts=$(cast block "$head" --field timestamp --rpc-url "$RPC_URL")
  now=$(date +%s)
  age=$((now - head_ts))
  echo "chain_id=25 head_block=$head head_ts=$head_ts age_s=$age"
  [[ "$age" -le 600 ]] || { echo "ABORT: Cronos head stale (${age}s old)" >&2; exit 1; }

  check_hash "$POOL" "$H_POOL" POOL
  check_hash "$SINGLE" "$H_SINGLE" SINGLE
  check_hash "$USDC_B" "$H_USDCB" USDC_B
  check_hash "$USDC_N" "$H_USDCN" USDC_N
  check_hash "$PAIR" "$H_PAIR" PAIR
  check_hash "$ROUTER" "$H_ROUTER" ROUTER
  check_hash "$V3ROUTER" "$H_V3" V3ROUTER

  local staked rp bal st rt end rpb acc last r0 r1
  staked=$(cast call "$POOL" "stakedToken()(address)" --rpc-url "$RPC_URL" | tr 'A-F' 'a-f')
  rt=$(cast call "$POOL" "rewardToken()(address)" --rpc-url "$RPC_URL" | tr 'A-F' 'a-f')
  [[ "$staked" == "${SINGLE,,}" && "$rt" == "${SINGLE,,}" ]] || { echo "ABORT: staked/reward token changed" >&2; exit 1; }
  bal=$(cast call "$SINGLE" "balanceOf(address)(uint256)" "$POOL" --rpc-url "$RPC_URL" | awk '{print $1}')
  st=$(cast call "$POOL" "totalStaked()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
  end=$(cast call "$POOL" "bonusEndBlock()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
  rpb=$(cast call "$POOL" "rewardPerBlock()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
  acc=$(cast call "$POOL" "accTokenPerShare()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
  last=$(cast call "$POOL" "lastRewardBlock()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
  local res; res=$(cast call "$PAIR" "getReserves()(uint112,uint112,uint32)" --rpc-url "$RPC_URL" --json | jq -r '.[0],.[1]')
  r0=$(echo "$res" | sed -n '1p'); r1=$(echo "$res" | sed -n '2p')
  echo "stakedToken=$staked rewardToken=$rt"
  echo "pool_SINGLE_balance=$bal totalStaked=$st bonusEndBlock=$end rewardPerBlock=$rpb acc=$acc lastRewardBlock=$last"
  echo "pair_reserves SINGLE=$r0 USDC=$r1"

  [[ "$bal" == "$EXPECTED_STAKED" && "$st" == "$EXPECTED_STAKED" ]] || { echo "ABORT: pool balance/totalStaked changed (already short/exploited or new stake)" >&2; exit 1; }
  [[ "$end" == "$BONUS_END" && "$rpb" == "$EXPECTED_RPB" ]] || { echo "ABORT: bonusEnd/rewardPerBlock changed" >&2; exit 1; }
  [[ "$r0" == "$EXPECTED_PAIR_R0" && "$r1" == "$EXPECTED_PAIR_R1" ]] || { echo "ABORT: SINGLE/USDC pair reserves changed from pinned state" >&2; exit 1; }
  blocks_left=$((BONUS_END - head))
  echo "blocks_to_bonusEnd=$blocks_left (~$((blocks_left / 2 ))s at 0.5s/block; est maturity date 2027-01-15..19; exact gate block $BONUS_END)"
  echo "  WARNING: VERDICT NO-GO — 24.5-day lock; break-even needs +48.4% SINGLE price / zero arbitrage;"
  echo "  fork-proven price-normalising arb produces -151 USDC loss on 500 USDC spend."
}

signer_or_abort() {
  local mode="$1"
  [[ "${CONFIRM_BROADCAST:-}" == "YES_I_UNDERSTAND" ]] || { echo "ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND" >&2; exit 1; }
  : "${PRIVATE_KEY:?set PRIVATE_KEY in env only (never commit or paste)}"
  local signer
  signer=$(cast wallet address --private-key "$PRIVATE_KEY")
  ATTACKER_ADDRESS="${ATTACKER_ADDRESS:-$signer}"
  [[ "${ATTACKER_ADDRESS,,}" == "${signer,,}" ]] || { echo "ABORT: ATTACKER_ADDRESS != derived key address $signer" >&2; exit 1; }
  echo "$signer"
}

case "$MODE" in
  --dry-run)
    preflight
    echo "[dry-run] Fork tests at Cronos block $PIN_BLOCK"
    forge test --match-path test/EX54Fork.t.sol --fork-url "$RPC_URL" --fork-block-number "$PIN_BLOCK" -vv
    echo "[dry-run] Broadcaster script simulation PHASE=ENTER (DRY_RUN=1, in-memory tokens)"
    DRY_RUN=1 PHASE=ENTER ATTACKER_ADDRESS="${ATTACKER_ADDRESS:-0x000000000000000000000000000000000000bEEF}" \
      forge script script/EX54SingleFinance.s.sol:EX54SingleFinance \
      --rpc-url "$RPC_URL" --fork-block-number "$PIN_BLOCK" -vvv
    echo "[dry-run] Broadcaster script FULL lifecycle simulation PHASE=EXIT (enters, rolls to bonusEnd, exits)"
    DRY_RUN=1 PHASE=EXIT ATTACKER_ADDRESS="${ATTACKER_ADDRESS:-0x000000000000000000000000000000000000bEEF}" \
      forge script script/EX54SingleFinance.s.sol:EX54SingleFinance \
      --rpc-url "$RPC_URL" --fork-block-number "$PIN_BLOCK" -vvv
    echo "DRY-RUN COMPLETE. No transaction broadcast. (Verdict NO-GO: do not broadcast without accepting risk.)"
    ;;
  --broadcast-enter)
    preflight
    head=$(cast block-number --rpc-url "$RPC_URL")
    (( head < BONUS_END )) || { echo "ABORT: bonusEndBlock already reached; cannot enter at block $head" >&2; exit 1; }
    signer=$(signer_or_abort enter)
    BROADCAST_RPC_URL="${BROADCAST_RPC_URL:-$RPC_URL}"
    bcast_chain=$(cast chain-id --rpc-url "$BROADCAST_RPC_URL")
    [[ "$bcast_chain" == "25" ]] || { echo "ABORT: BROADCAST_RPC_URL chain id=$bcast_chain expected 25" >&2; exit 1; }
    spend="${SPEND_USDC:-490000000}"
    use_native="${USE_NATIVE_USDC:-1}"
    if [[ "$use_native" == "1" ]]; then in_tok="$USDC_N"; else in_tok="$USDC_B"; fi
    bal=$(cast call "$in_tok" "balanceOf(address)(uint256)" "$signer" --rpc-url "$RPC_URL" | awk '{print $1}')
    (( bal >= spend )) || { echo "ABORT: signer has $bal input USDC units < SPEND_USDC $spend" >&2; exit 1; }
    [[ -n "${MIN_SINGLE_OUT:-}" ]] || { echo "ABORT: set MIN_SINGLE_OUT (e.g. expected SINGLE * 0.97) for broadcast" >&2; exit 1; }
    echo "  signer=$signer spend=$spend use_native=$use_native minSingleOut=$MIN_SINGLE_OUT"
    echo "  broadcast_rpc=$BROADCAST_RPC_URL (Cronos CometBFT FIFO public mempool; no Flashbots; prefer own/private RPC or BlockPi MEV-protection / 1inch Tx Gateway)"
    echo "  CONFIRM_BROADCAST accepted; broadcasting ENTER (approve/swap/deposit; 24.5d lock begins)"
    DRY_RUN=0 PHASE=ENTER ATTACKER_ADDRESS="$ATTACKER_ADDRESS" \
      forge script script/EX54SingleFinance.s.sol:EX54SingleFinance \
      --rpc-url "$BROADCAST_RPC_URL" --broadcast -vvv
    echo "ENTER complete. Store your stake; run --broadcast-exit at/after Cronos block $BONUS_END."
    echo "Explorer: https://explorer.cronos.com/address/$POOL"
    ;;
  --broadcast-exit)
    preflight
    head=$(cast block-number --rpc-url "$RPC_URL")
    (( head >= BONUS_END )) || { echo "ABORT: not yet — bonusEndBlock $BONUS_END, head $head" >&2; exit 1; }
    signer=$(signer_or_abort exit)
    BROADCAST_RPC_URL="${BROADCAST_RPC_URL:-$RPC_URL}"
    bcast_chain=$(cast chain-id --rpc-url "$BROADCAST_RPC_URL")
    [[ "$bcast_chain" == "25" ]] || { echo "ABORT: BROADCAST_RPC_URL chain id=$bcast_chain expected 25" >&2; exit 1; }
    amt=$(cast call "$POOL" "userInfo(address)(uint256,uint256)" "$signer" --rpc-url "$RPC_URL" | awk 'NR==1{print $1}')
    (( amt > 0 )) || { echo "ABORT: signer has zero stake in SmartChef p40" >&2; exit 1; }
    [[ -n "${MIN_USDC_OUT:-}" ]] || { echo "ABORT: set MIN_USDC_OUT (e.g. expected USDC * 0.95) for broadcast" >&2; exit 1; }
    echo "  signer=$signer staked_SINGLE=$amt minUsdcOut=$MIN_USDC_OUT"
    echo "  broadcast_rpc=$BROADCAST_RPC_URL (Cronos FIFO; submit promptly at/after block $BONUS_END; existing stakers can withdraw first)"
    echo "  CONFIRM_BROADCAST accepted; broadcasting EXIT (withdraw + sell all received SINGLE)"
    DRY_RUN=0 PHASE=EXIT ATTACKER_ADDRESS="$ATTACKER_ADDRESS" \
      forge script script/EX54SingleFinance.s.sol:EX54SingleFinance \
      --rpc-url "$BROADCAST_RPC_URL" --broadcast -vvv
    echo "EXIT complete. Verify on https://explorer.cronos.com/address/$POOL"
    ;;
esac
