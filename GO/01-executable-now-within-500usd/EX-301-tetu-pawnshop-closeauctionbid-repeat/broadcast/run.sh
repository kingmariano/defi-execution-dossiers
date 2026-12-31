#!/usr/bin/env bash
# EX-301 Tetu Pawnshop repeated closeAuctionBid drain — guarded wrapper (Polygon, chain id 137).
# VERDICT: GO (executable_within_budget). Default is --dry-run (read-only preflight + fork tests).
# Never put keys or key-bearing RPC URLs in any file; export them in env only.
set -euo pipefail
cd "$(dirname "$0")"

RPC="${POLYGON_RPC_URL:-${RPC_URL:-}}"
if [ -z "$RPC" ]; then
  echo "ABORT: set POLYGON_RPC_URL (archive-capable for PIN_BLOCK>0; latest works with PIN_BLOCK=0). env only." >&2
  exit 1
fi
MODE="${1:---dry-run}"
PIN_BLOCK="${PIN_BLOCK:-0}"

VAULT=0xBA12222222228d8Ba445958a75a0704d566BF2C8
TETU=0x255707B70BF90aa112006E1b07B9AeA6De021424
USDC_E=0x2791Bca1f2de4661ED88A30C99A7a9449Aa84174
USDT=0xc2132D05D31c914A87C6611C10748AEb04B58e8F
DAI=0x8f3Cf7ad23Cd3CaDbD9735AFf958023239c6A063
UNI=0xb33EaAd8d922B1083446DC23f610c2567fB5180f
WPOL=0x0d500B1d8E8eF31E21C99d1Db9A6444d3ADf1270
SHOP_MAIN=0x0c9FA52D7Ed12a6316d3738c80931eCbC6C49907
SHOP_102A=0xe57527957CC0DF30D9B102AAdbB9Ff7d04469279
SHOP_103B=0x77E3012dD1d768B4897AB20062722c078B388297
SHOP_105B=0xDeABAd6Cf2Ffc7357651D0C52739536e89870532
HASH_MAIN=0x9814a6fa6391cf1c8fb36e9367a2e1a7f856d431b4f34c8d8adfe97a3d2e60e7
HASH_102A=0x416452b73bd907497987e2c6ec69869df282f7d74f89683e6bbb8793ecd6551e
HASH_103B=0x80697e3b52d96795c24753f80ba9066c0a44df28d032ddf39c1dce94a5e2f7f0
HASH_105B=0x847e73dded9d4a22e697403daa41469a02b187187cade1264b15a082853e39aa

preflight() {
  echo "== EX-301 Tetu Pawnshop preflight (read-only) =="
  local chain head ts now age hash bal
  chain=$(cast chain-id --rpc-url "$RPC")
  [ "$chain" = "137" ] || { echo "ABORT: chain id $chain != 137 (Polygon)" >&2; exit 1; }
  head=$(cast block-number --rpc-url "$RPC")
  ts=$(cast block "$head" --field timestamp --rpc-url "$RPC")
  now=$(date +%s); age=$((now - ts))
  echo "chain_id=137 head_block=$head head_timestamp=$ts age_s=$age pin_block=${PIN_BLOCK}"
  if [ "$PIN_BLOCK" = "0" ] && [ "$age" -gt 600 ]; then echo "ABORT: head stale (${age}s)" >&2; exit 1; fi

  for item in "MAIN:$SHOP_MAIN:$HASH_MAIN" "102A:$SHOP_102A:$HASH_102A" "103B:$SHOP_103B:$HASH_103B" "105B:$SHOP_105B:$HASH_105B"; do
    IFS=: read -r name addr want <<< "$item"
    hash=$(cast keccak "$(cast code "$addr" --rpc-url "$RPC")")
    [ "$hash" = "$want" ] || { echo "ABORT: $name codehash changed: $hash" >&2; exit 1; }
    echo "shop_$name codehash_ok=$hash"
  done

  # Exact target balances at pin (balances embedded in the atomic executor).
  check_bal() { local tok=$1 holder=$2 want=$3 label=$4; local got
    got=$(cast call "$tok" "balanceOf(address)(uint256)" "$holder" --rpc-url "$RPC" | awk '{print $1}')
    [ "$got" = "$want" ] || { echo "ABORT: $label balance changed: got $got want $want" >&2; exit 1; }
  }
  check_bal "$USDC_E" "$SHOP_105B" 8360000 usdc105b
  check_bal "$USDC_E" "$SHOP_102A" 5000000 usdc102a
  check_bal "$USDC_E" "$SHOP_103B" 113000 usdc103b
  check_bal "$USDT" "$SHOP_105B" 1100000 usdt105b
  check_bal "$USDT" "$SHOP_102A" 1000010 usdt102a
  check_bal "$USDT" "$SHOP_103B" 1000000 usdt103b
  check_bal "$DAI" "$SHOP_102A" 1600000000000000 dai102a
  check_bal "$UNI" "$SHOP_105B" 1100000000000000100 uni105b
  check_bal "$WPOL" "$SHOP_105B" 1000000000000000000 wpol105b
  check_bal "$TETU" "$SHOP_105B" 591750000000000000000 tetu105b
  check_bal "$TETU" "$SHOP_102A" 11002200000000000004 tetu102a
  check_bal "$TETU" "$SHOP_103B" 397001000000000000000 tetu103b
  echo "all_12_target_balances_ok"

  local fee
  fee=$(cast call 0xce88686553686DA562CE7Cea497CE749DA109f9F "getFlashLoanFeePercentage()(uint256)" --rpc-url "$RPC" | awk '{print $1}')
  [ "$fee" = "0" ] || { echo "ABORT: Balancer flashloan fee changed to $fee" >&2; exit 1; }
  ge() { python3 -c 'import sys; sys.exit(0 if int(sys.argv[1])>=int(sys.argv[2]) else 1)' "$1" "$2"; }
  local v
  v=$(cast call "$WPOL" "balanceOf(address)(uint256)" "$VAULT" --rpc-url "$RPC" | awk '{print $1}'); ge "$v" 1000000000000000000 || { echo "ABORT: Vault WPOL liquidity low $v" >&2; exit 1; }
  v=$(cast call "$USDC_E" "balanceOf(address)(uint256)" "$VAULT" --rpc-url "$RPC" | awk '{print $1}'); ge "$v" 13473000 || { echo "ABORT: Vault USDC.e liquidity low $v" >&2; exit 1; }
  v=$(cast call "$USDT" "balanceOf(address)(uint256)" "$VAULT" --rpc-url "$RPC" | awk '{print $1}'); ge "$v" 3100010 || { echo "ABORT: Vault USDT liquidity low $v" >&2; exit 1; }
  v=$(cast call "$DAI" "balanceOf(address)(uint256)" "$VAULT" --rpc-url "$RPC" | awk '{print $1}'); ge "$v" 1600000000000000 || { echo "ABORT: Vault DAI liquidity low $v" >&2; exit 1; }
  v=$(cast call "$UNI" "balanceOf(address)(uint256)" "$VAULT" --rpc-url "$RPC" | awk '{print $1}'); ge "$v" 1100000000000000000 || { echo "ABORT: Vault UNI liquidity low $v" >&2; exit 1; }
  echo "balancer_fee=0 and five-token liquidity sufficient"
}

case "$MODE" in
  --dry-run)
    preflight
    echo "[dry-run] Fork verification at PIN_BLOCK=$PIN_BLOCK (0=latest)"
    POLYGON_RPC_URL="$RPC" PIN_BLOCK="$PIN_BLOCK" FOUNDRY_OUT="${FOUNDRY_OUT:-/tmp/ex301_out}" FOUNDRY_CACHE_PATH="${FOUNDRY_CACHE_PATH:-/tmp/ex301_cache}" \
      forge test --match-path test/TetuFork.t.sol -vv --fork-retries 3 --fork-retry-backoff 1 -j 1
    echo "[dry-run] Build + size check (no broadcast)"
    FOUNDRY_OUT="${FOUNDRY_OUT:-/tmp/ex301_out}" FOUNDRY_CACHE_PATH="${FOUNDRY_CACHE_PATH:-/tmp/ex301_cache}" \
      forge build --sizes
    echo "DRY-RUN COMPLETE. Expected net now ~\$21.30 after gas/bridge/DEX costs (gross exit ~21.56 USDC)."
    ;;
  --broadcast)
    : "${PRIVATE_KEY:?set PRIVATE_KEY in env only (never commit)}"
    [ "${CONFIRM_BROADCAST:-NO}" = "YES" ] || { echo "ABORT: set CONFIRM_BROADCAST=YES" >&2; exit 1; }
    [ "${CONFIRM_POLYGON_MAINNET:-NO}" = "YES" ] || { echo "ABORT: set CONFIRM_POLYGON_MAINNET=YES" >&2; exit 1; }
    preflight
    owner=$(cast wallet address --private-key "$PRIVATE_KEY")
    pol=$(cast balance "$owner" --rpc-url "$RPC")
    echo "owner=$owner pol_balance_wei=$pol (need >= 4.5 POL for ~14.9M gas at 275 gwei)"
    python3 -c 'import sys; sys.exit(0 if int(sys.argv[1])>=int(sys.argv[2]) else 1)' "$pol" 4500000000000000000 || { echo "ABORT: POL balance < 4.5 POL; fund via LayerSwap/LI.FI or CEX first" >&2; exit 1; }
    echo "[LIVE] broadcasting single atomic TetuAtomicDeployer creation (constructor drains all 12 pairs)"
    read -r -p "Type BROADCAST to continue on Polygon mainnet: " ok
    [ "$ok" = "BROADCAST" ] || { echo "aborted"; exit 1; }
    GAS_LIMIT="${GAS_LIMIT:-16000000}"
    FOUNDRY_OUT="${FOUNDRY_OUT:-/tmp/ex301_out}" FOUNDRY_CACHE_PATH="${FOUNDRY_CACHE_PATH:-/tmp/ex301_cache}" \
      FOUNDRY_BROADCAST="${FOUNDRY_BROADCAST:-/tmp/ex301_broadcast}" \
      forge script script/TetuDrain.s.sol:TetuDrainScript \
      --rpc-url "$RPC" --broadcast --slow --gas-limit "$GAS_LIMIT" -vv
    echo "Broadcast complete. Now perform exit swaps (see README) then Across USDC -> Ethereum."
    ;;
  *)
    echo "usage: $0 [--dry-run|--broadcast]  (export POLYGON_RPC_URL; broadcast needs PRIVATE_KEY, CONFIRM_BROADCAST=YES, CONFIRM_POLYGON_MAINNET=YES)" >&2
    exit 2
    ;;
esac
