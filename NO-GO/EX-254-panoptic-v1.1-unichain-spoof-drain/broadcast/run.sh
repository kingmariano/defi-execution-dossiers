#!/usr/bin/env bash
# EX-254 Panoptic V1.1 Unichain guarded runner.
# Default = DRY-RUN fork test at block 67844641 (Pyth mocked only for what-if proof; negative test confirms live StalePrice).
# Live broadcast requires --broadcast + CONFIRM_BROADCAST=YES_EX254_NO_GO + PRIVATE_KEY env AND fresh Pyth reads
# (currently impossible: Pyth feeds stale, Hermes crypto-spot, replay fails InvalidWormholeVaa).
# Verdict NO-GO: oracle gate not manufacturable + all-in net ~$2.90 < $5.
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"
while [[ $# -gt 0 ]]; do
  case "$1" in
    --broadcast) MODE="broadcast"; shift ;;
    --dry-run) MODE="dry-run"; shift ;;
    *) echo "ABORT: unknown arg $1" >&2; exit 2 ;;
  esac
done

RPC_URL="${RPC_URL:-https://mainnet.unichain.org}"
export RPC_URL
CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
[[ "$CHAIN_ID" == "130" ]] || { echo "ABORT: chain id $CHAIN_ID != 130 (Unichain)" >&2; exit 2; }

PYTH=0x2880aB155794e7179c9eE2e38200202908C17B43
FEED_ETH=0xff61491a931112ddf1bd8147cd1b641375f79f5825126d665480874634fd0ace
FEED_BTC=0xe62df6c8b4a85fe1a67db44dc12de5db330f7ac66b72dc658afedf0f4a415b43
POOL_IMPL=0x0000000000035D9945Bf4d24393828e920376bAe
CT_IMPL=0x00000000000308eA65EdD5142b8189A17D2DEcFA
EXPECT_POOL_IMPL_HASH=0x28ee1170d0fa309fef7c75ab6fef8611e975339d168f7fef1c9059b05cb4c76e
EXPECT_CT_IMPL_HASH=0x733873401000c64b1e3a8d69e062642903b9973903235bb99fce2026116ed116

GOT_POOL_HASH="$(cast codehash "$POOL_IMPL" --rpc-url "$RPC_URL")"
GOT_CT_HASH="$(cast codehash "$CT_IMPL" --rpc-url "$RPC_URL")"
[[ "${GOT_POOL_HASH,,}" == "${EXPECT_POOL_IMPL_HASH,,}" ]] || { echo "ABORT: PanopticPool impl codehash changed: $GOT_POOL_HASH" >&2; exit 2; }
[[ "${GOT_CT_HASH,,}" == "${EXPECT_CT_IMPL_HASH,,}" ]] || { echo "ABORT: CollateralTracker impl codehash changed: $GOT_CT_HASH" >&2; exit 2; }

# Live tracked idle balances (s_poolAssets, first return value of getPoolData)
ED0="$(cast call 0x6F1bB1226B7dA982194444Ffae8418c7a9EF1DE9 'getPoolData()(uint256,uint256,uint256)' --rpc-url "$RPC_URL" | sed -n '1p' | awk '{print $1}')"
CC0="$(cast call 0x43B13eFb1Dc2eb5268B6C741255425644164abfA 'getPoolData()(uint256,uint256,uint256)' --rpc-url "$RPC_URL" | sed -n '1p' | awk '{print $1}')"
SIX0="$(cast call 0x3281055789036D518EC148BCAAa35586Cbc8e6A6 'getPoolData()(uint256,uint256,uint256)' --rpc-url "$RPC_URL" | sed -n '1p' | awk '{print $1}')"
[[ "$ED0" == "1006513046490307" ]] || { echo "ABORT: ed26 s_poolAssets changed: $ED0" >&2; exit 2; }
[[ "$CC0" == "22118" ]] || { echo "ABORT: cc48 s_poolAssets changed: $CC0" >&2; exit 2; }
[[ "$SIX0" == "17788" ]] || { echo "ABORT: 6d12 s_poolAssets changed: $SIX0" >&2; exit 2; }

PYTH_OK=0
if cast call "$PYTH" 'getPriceNoOlderThan(bytes32,uint256)(int64,uint64,int32,uint256)' "$FEED_ETH" 7200 --rpc-url "$RPC_URL" >/dev/null 2>&1 && \
   cast call "$PYTH" 'getPriceNoOlderThan(bytes32,uint256)(int64,uint64,int32,uint256)' "$FEED_BTC" 7200 --rpc-url "$RPC_URL" >/dev/null 2>&1; then
  PYTH_OK=1
fi
GP="$(cast gas-price --rpc-url "$RPC_URL")"
echo "Preflight OK: chain=130 poolImplHash=$GOT_POOL_HASH ctImplHash=$GOT_CT_HASH ed26_idle=$ED0 cc48_idle=$CC0 6d12_idle=$SIX0 gasPriceWei=$GP pyth_fresh=$PYTH_OK"
echo "VERDICT NO-GO: tracked gross ~\$3.13, all-in ~\$2.90 < \$5; live Pyth feeds stale and gate not manufacturable."

if [[ "$MODE" == "broadcast" ]]; then
  [[ "${CONFIRM_BROADCAST:-}" == "YES_EX254_NO_GO" ]] || { echo "ABORT: broadcast requires CONFIRM_BROADCAST=YES_EX254_NO_GO" >&2; exit 2; }
  [[ -n "${PRIVATE_KEY:-}" ]] || { echo "ABORT: broadcast requires PRIVATE_KEY env var (never stored in files)" >&2; exit 2; }
  if [[ "$PYTH_OK" != "1" ]]; then
    echo "ABORT: Pyth ETH/BTC getPriceNoOlderThan(7200) reverts StalePrice. Oracle gate unsatisfiable today (see evidence/pyth_gate_negative_controls.json); exploit path reverts StalePrice." >&2
    exit 2
  fi
  SENDER="$(cast wallet address --private-key "$PRIVATE_KEY")"
  ETH_BAL="$(cast balance "$SENDER" --rpc-url "$RPC_URL")"
  U0="$(cast call 0x9151434b16b9763660705744891fA906F660EcC5 'balanceOf(address)(uint256)' "$SENDER" --rpc-url "$RPC_URL" | awk '{print $1}')"
  UC="$(cast call 0x078D782b760474a361dDA0AF3839290b0EF57AD6 'balanceOf(address)(uint256)' "$SENDER" --rpc-url "$RPC_URL" | awk '{print $1}')"
  WB="$(cast call 0x927B51f251480a681271180DA4de28D44EC4AfB8 'balanceOf(address)(uint256)' "$SENDER" --rpc-url "$RPC_URL" | awk '{print $1}')"
  python3 -c "import sys; sys.exit(0 if int(sys.argv[1])>=4026052185961228+10**15 else 1)" "$ETH_BAL" || { echo "ABORT: sender ETH below 0.004026 ETH capital + gas" >&2; exit 2; }
  python3 -c "import sys; sys.exit(0 if int(sys.argv[1])>=99008 else 1)" "$U0" || { echo "ABORT: sender USDT0 $U0 < 99008 raw" >&2; exit 2; }
  python3 -c "import sys; sys.exit(0 if int(sys.argv[1])>=88472 else 1)" "$UC" || { echo "ABORT: sender USDC $UC < 88472 raw" >&2; exit 2; }
  python3 -c "import sys; sys.exit(0 if int(sys.argv[1])>=13012 else 1)" "$WB" || { echo "ABORT: sender WBTC $WB < 13012 sats" >&2; exit 2; }
  echo "LIVE BROADCAST MODE (NO-GO): sender=$SENDER ethWei=$ETH_BAL usdt0=$U0 usdc=$UC wbtc=$WB"
  forge script script/PanopticV11Guard.s.sol:PanopticV11Guard --rpc-url "$RPC_URL" --broadcast --slow -vv
else
  echo "DRY-RUN mode: fork tests at block 67844641 (Pyth mocked only in positive what-if test; live StalePrice negative control)."
  forge test --fork-url "$RPC_URL" --fork-block-number 67844641 --match-path test/ForkDryRun.t.sol -vv
  echo "DRY-RUN complete. No transaction was signed or broadcast."
fi
