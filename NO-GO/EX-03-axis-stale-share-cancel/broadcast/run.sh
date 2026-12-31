#!/usr/bin/env bash
# EX-03 Axis StakedUSDx stale-share cancellation — guarded wrapper.
# VERDICT: NO-GO (no_go). Default mode is read-only preflight + fork tests.
# Never put key material or key-bearing RPC URLs in a file. Export RPC_URL and PRIVATE_KEY in env only.
set -euo pipefail
cd "$(dirname "$0")"

RPC_URL_EFF="${RPC_URL:-${ETH_RPC_URL:-}}"
if [ -z "$RPC_URL_EFF" ]; then
  echo "ABORT: set RPC_URL (or ETH_RPC_URL) to an Ethereum mainnet RPC; use archived/standard RPC for reads." >&2
  exit 1
fi

USDX=0xa1fA7777974312f7d801A8880714a218F76233f8
VAULT=0xEB892628D1E58BC475A6dCB7F5dBC4F591632AA4
IMPL=0x1D8191c20c06c5628f1a977bc6D6aFe7dD541cf2
IMPL_HASH=0x16a19f7582c45b67e1f16271cff626ba183e4c14c8f21ccb8698d649e00766b3
PIN_BLOCK="${PIN_BLOCK:-26682367}"
MODE="${1:---dry-run}"

preflight() {
  echo "== EX-03 Axis preflight (read-only) =="
  local chain head ts now age hash
  chain=$(cast chain-id --rpc-url "$RPC_URL_EFF")
  if [ "$chain" != "1" ]; then echo "ABORT: chain id $chain != 1 (Ethereum mainnet)" >&2; exit 1; fi
  head=$(cast block-number --rpc-url "$RPC_URL_EFF")
  ts=$(cast block "$head" --field timestamp --rpc-url "$RPC_URL_EFF")
  now=$(date +%s)
  age=$((now - ts))
  echo "chain_id=1 head_block=$head head_timestamp=$ts age_s=$age"
  if [ "$age" -gt 600 ]; then echo "ABORT: head is stale (${age}s old); wrong chain/rpc?" >&2; exit 1; fi

  hash=$(cast keccak "$(cast code "$IMPL" --rpc-url "$RPC_URL_EFF")")
  if [ "$hash" != "$IMPL_HASH" ]; then echo "ABORT: StakedUSDx impl codehash changed: $hash" >&2; exit 1; fi
  echo "StakedUSDx impl codehash OK ($IMPL_HASH)"

  local dp up
  dp=$(cast call "$VAULT" "depositPaused()(bool)" --rpc-url "$RPC_URL_EFF" | awk '{print $1}')
  up=$(cast call "$USDX" "paused()(bool)" --rpc-url "$RPC_URL_EFF" | awk '{print $1}')
  echo "depositPaused=$dp usdxPaused=$up"
  [ "$dp" = "false" ] || { echo "ABORT: deposits paused" >&2; exit 1; }
  [ "$up" = "false" ] || { echo "ABORT: USDx paused" >&2; exit 1; }

  echo "getVaultState:"
  cast call "$VAULT" "getVaultState()((uint256,uint256,uint256,uint256,uint256,uint256,uint256,uint256,uint256,uint256,bool))" --rpc-url "$RPC_URL_EFF"
  echo "rewardState (accounted, unvested, rate, periodFinish, lastUpdated):"
  cast call "$VAULT" "rewardState()((uint256,uint256,uint256,uint256,uint256))" --rpc-url "$RPC_URL_EFF"
  unvested=$(cast call "$VAULT" "rewardState()((uint256,uint256,uint256,uint256,uint256))" --rpc-url "$RPC_URL_EFF" --json | jq -r '.[0][1]')
  period_finish=$(cast call "$VAULT" "rewardState()((uint256,uint256,uint256,uint256,uint256))" --rpc-url "$RPC_URL_EFF" --json | jq -r '.[0][3]')
  echo "unvestedRewards=$unvested periodFinish=$period_finish head_ts=$ts"
  echo "redemptionControls:"
  cast call "$VAULT" "redemptionControls()((uint256,uint256,bool,bool,bool,bool,address,uint256))" --rpc-url "$RPC_URL_EFF"
  echo "Wave window closes at periodFinish=$period_finish; active_reward_vesting=$([ "$period_finish" -gt "$ts" ] && echo yes || echo no)"
}

case "$MODE" in
  --dry-run)
    preflight
    echo "[dry-run] Running fork verification at pinned block $PIN_BLOCK (no broadcast)"
    FOUNDRY_OUT="${FOUNDRY_OUT:-/tmp/ex03_axis_out}" \
    FOUNDRY_CACHE_PATH="${FOUNDRY_CACHE_PATH:-/tmp/ex03_axis_cache}" \
    forge test --fork-url "$RPC_URL_EFF" --fork-block-number "$PIN_BLOCK" --match-path test/AxisForkVerification.t.sol -vv
    echo "DRY-RUN COMPLETE. EX-03 is NO-GO: do not broadcast without an observed third-party deposit and CONFIRM_NO_GO_OVERRIDE=YES."
    ;;
  --broadcast)
    : "${PRIVATE_KEY:?set PRIVATE_KEY in env only (never commit)}"
    [ "${CONFIRM_BROADCAST:-NO}" = "YES" ] || { echo "ABORT: set CONFIRM_BROADCAST=YES to broadcast" >&2; exit 1; }
    [ "${CONFIRM_NO_GO_OVERRIDE:-NO}" = "YES" ] || { echo "ABORT: EX-03 is NO-GO; set CONFIRM_NO_GO_OVERRIDE=YES only if you accept the conditional victim-deposit/capital risk" >&2; exit 1; }
    preflight
    echo "[LIVE] broadcasting AxisStaleShareAttack MODE=${MODE_ENV:-${MODE:-open}} via RPC_URL; prefer submit.sh for Flashbots Protect/MEV Blocker private routing."
    read -r -p "Type BROADCAST to continue: " ok
    [ "$ok" = "BROADCAST" ] || { echo "aborted"; exit 1; }
    : "${MODE_ENV:?for --broadcast set MODE_ENV=open|cancel (and ATTACK_USDX or REQUEST_ID)}"
    MODE="$MODE_ENV" forge script src/AxisStaleShareAttack.s.sol:AxisStaleShareAttack \
      --rpc-url "$RPC_URL_EFF" --broadcast -vvvv
    ;;
  *)
    echo "usage: $0 [--dry-run|--broadcast]  (export RPC_URL; for broadcast also PRIVATE_KEY, MODE_ENV=open|cancel, CONFIRM_BROADCAST=YES, CONFIRM_NO_GO_OVERRIDE=YES)" >&2
    exit 2
    ;;
esac
