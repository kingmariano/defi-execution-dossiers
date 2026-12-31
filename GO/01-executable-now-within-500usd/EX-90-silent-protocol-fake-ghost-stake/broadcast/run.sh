#!/usr/bin/env bash
# EX-90 Silent Protocol RewardDistributor.stakeGhost — guarded wrapper.
# VERDICT: GO (executable_within_budget; emission accrual ~7d for first claim).
# Default is read-only preflight + local fork tests. Broadcast requires explicit env confirms.
# Never put keys or key-bearing RPC URLs in files; export RPC_URL and PRIVATE_KEY from env only.
set -euo pipefail
cd "$(dirname "$0")"

RPC="${RPC_URL:-${ETH_RPC_URL:-}}"
[ -n "$RPC" ] || { echo "ABORT: set RPC_URL to an Ethereum mainnet RPC (env only)" >&2; exit 1; }

RD=0xEc9d072e09641FB70Ac8B7B5Cda6217D0c517398
GHOST=0x15Acb6Cfff11FB49ac81c686A60fE2db3b6596AE
SHHH=0x3F9EBc26a5B327C2982Ec0A80C5BdAd589D59EF0
PAIR=0x54b866bA55deB44eF7549B245234d01Df632c837
ROUTER=0x7a250d5630B4cF539739dF2C5dAcb4c659F2488D
MODE="${1:---dry-run}"

preflight() {
  echo "== EX-90 Silent Protocol preflight (read-only) =="
  local chain head ts now age
  chain=$(cast chain-id --rpc-url "$RPC")
  [ "$chain" = "1" ] || { echo "ABORT: chain id $chain != 1 (Ethereum mainnet)" >&2; exit 1; }
  head=$(cast block-number --rpc-url "$RPC")
  ts=$(cast block "$head" --field timestamp --rpc-url "$RPC")
  now=$(date +%s); age=$((now - ts))
  echo "chain_id=1 head_block=$head head_timestamp=$ts age_s=$age"
  [ "$age" -lt 600 ] || { echo "ABORT: RPC head stale (${age}s)" >&2; exit 1; }

  local rd_code gh_code sh_code pair_code
  rd_code=$(cast code "$RD" --rpc-url "$RPC")
  gh_code=$(cast code "$GHOST" --rpc-url "$RPC")
  sh_code=$(cast code "$SHHH" --rpc-url "$RPC")
  pair_code=$(cast code "$PAIR" --rpc-url "$RPC")
  [ "$(cast keccak "$rd_code")" = "0x514d272e7f7547e049274b9f55c98959f264cb0dc5e03af55f0320aa166106c4" ] || { echo "ABORT: RewardDistributor codehash changed" >&2; exit 1; }
  [ "$(cast keccak "$gh_code")" = "0x08795872431b6715e53aede79b1ea33341d7376b94aea529eb3a41e2f2202332" ] || { echo "ABORT: GHOST codehash changed" >&2; exit 1; }
  [ "$(cast keccak "$sh_code")" = "0xfb160dd28c37dafd21f88736ae4cc9aba8dedb6d2cba19139b6eb188c869e3b8" ] || { echo "ABORT: SHHH codehash changed" >&2; exit 1; }
  [ "$(cast keccak "$pair_code")" = "0x5b83bdbcc56b2e630f2807bbadd2b0c21619108066b92a58de081261089e9ce5" ] || { echo "ABORT: SHHH/WETH pair codehash changed" >&2; exit 1; }

  local paused init total rr weth_res
  paused=$(cast call "$RD" "paused()(bool)" --rpc-url "$RPC" | awk '{print $1}')
  init=$(cast call "$RD" "isInitialized()(bool)" --rpc-url "$RPC" | awk '{print $1}')
  total=$(cast call "$RD" "getTotalCurrentStaked()(uint256)" --rpc-url "$RPC" | awk '{print $1}')
  rr=$(cast call "$RD" "ghostRewardState()(uint128,uint48,uint256,uint256,uint256)" --rpc-url "$RPC" | head -1 | awk '{print $1}')
  weth_res=$(cast call "$PAIR" "getReserves()(uint112,uint112,uint32)" --rpc-url "$RPC" | sed -n '2p' | awk '{print $1}')
  echo "paused=$paused isInitialized=$init totalCurrentStaked=$total ghostRewardRate=$rr pairWETH=$weth_res"
  [ "$paused" = "false" ] || { echo "ABORT: RewardDistributor paused" >&2; exit 1; }
  [ "$init" = "true" ] || { echo "ABORT: RewardDistributor not initialized" >&2; exit 1; }
  [ "$total" != "0" ] || { echo "ABORT: total staked zero" >&2; exit 1; }
  [ "$rr" != "0" ] || { echo "ABORT: ghost rewardRate zero" >&2; exit 1; }
  [ "$weth_res" != "0" ] || { echo "ABORT: SHHH/WETH pair has no WETH" >&2; exit 1; }
}

case "$MODE" in
  --dry-run)
    preflight
    if [ -z "${PRIVATE_KEY:-}" ]; then
      PRIVATE_KEY=$(cast wallet new --json | jq -r '.private_key // .data[0].private_key // .[0].private_key')
      export PRIVATE_KEY
      trap 'unset PRIVATE_KEY' EXIT
      echo "Using ephemeral in-memory signer for dry-run (never printed/written)."
    fi
    echo "[dry-run] Local fork tests (stake, 1d/7d accrual, claimAll, sell, negative controls)"
    FOUNDRY_OUT="${FOUNDRY_OUT:-/tmp/ex90_out}" \
    FOUNDRY_BROADCAST="${FOUNDRY_BROADCAST:-/tmp/ex90_broadcast}" \
    FOUNDRY_CACHE_PATH="${FOUNDRY_CACHE_PATH:-/tmp/ex90_cache}" \
      forge test --fork-url "$RPC" ${PIN_BLOCK:+--fork-block-number "$PIN_BLOCK"} --match-path test/SilentLive.t.sol -vv
    echo "[dry-run] Script simulation ACTION=stake STAKE_COUNT=${STAKE_COUNT:-3}"
    ACTION=stake STAKE_COUNT="${STAKE_COUNT:-3}" \
    FOUNDRY_OUT="${FOUNDRY_OUT:-/tmp/ex90_out}" \
    FOUNDRY_BROADCAST="${FOUNDRY_BROADCAST:-/tmp/ex90_broadcast}" \
    FOUNDRY_CACHE_PATH="${FOUNDRY_CACHE_PATH:-/tmp/ex90_cache}" \
      forge script script/SilentExploit.s.sol:SilentExploit --rpc-url "$RPC" -vv
    echo "DRY-RUN COMPLETE. No transaction signed/broadcast."
    ;;
  --broadcast)
    : "${PRIVATE_KEY:?set PRIVATE_KEY in env only (never commit)}"
    [ "${CONFIRM_BROADCAST:-NO}" = "YES" ] || { echo "ABORT: set CONFIRM_BROADCAST=YES" >&2; exit 1; }
    [ "${CONFIRM_MAINNET:-NO}" = "YES" ] || { echo "ABORT: set CONFIRM_MAINNET=YES" >&2; exit 1; }
    preflight
    ACTION="${ACTION:-stake}"
    echo "[LIVE] broadcasting ACTION=$ACTION from env PRIVATE_KEY (never printed) via PRIVATE_RPC_URL/RPC"
    read -r -p "Type BROADCAST to continue on Ethereum mainnet: " ok
    [ "$ok" = "BROADCAST" ] || { echo "aborted"; exit 1; }
    ACTION="$ACTION" STAKE_COUNT="${STAKE_COUNT:-20}" \
    FOUNDRY_OUT="${FOUNDRY_OUT:-/tmp/ex90_out}" \
    FOUNDRY_BROADCAST="${FOUNDRY_BROADCAST:-/tmp/ex90_broadcast}" \
    FOUNDRY_CACHE_PATH="${FOUNDRY_CACHE_PATH:-/tmp/ex90_cache}" \
      forge script script/SilentExploit.s.sol:SilentExploit --rpc-url "${PRIVATE_RPC_URL:-$RPC}" --broadcast --gas-limit "${GAS_LIMIT:-8000000}" -vvv
    ;;
  *)
    echo "usage: $0 [--dry-run|--broadcast]  (export RPC_URL; broadcast also PRIVATE_KEY, CONFIRM_BROADCAST=YES, CONFIRM_MAINNET=YES, ACTION=stake|claim)" >&2
    exit 2
    ;;
esac
