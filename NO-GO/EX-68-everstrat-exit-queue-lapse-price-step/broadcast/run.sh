#!/usr/bin/env bash
# EX-68 guarded launcher — preflight + dry-run default + chain-id/codehash checks +
# explicit confirmation gate. NO-GO: no live priced batch, keepers process within
# minutes, and conditional lapse step is sub-$0.06 / below gas on public liquidity.
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"
STAGE="${EX68_STAGE:-queue}"
FORK_SIM=0
usage() {
  cat <<'USAGE'
Usage: ./run.sh [--dry-run | --broadcast] [--stage queue|cancel|sell] [--fork-sim]
Env: RPC_URL (required full Ethereum mainnet read RPC; chain id 1),
     PRIVATE_KEY (required ONLY for --broadcast; never stored here),
     ATTACKER_ADDRESS (required for dry-run; derived from PRIVATE_KEY in broadcast),
     EX68_STAGE=queue|cancel|sell (default queue),
     EX68_WETH_IN (wei; default 200000000000000000 = 0.2 WETH; guard (0,1e18]),
     EX68_QUEUE_BPS (default 5000 = queue 50% of bought EVE),
     EX68_MIN_EVE_OUT (default 1), EX68_PRICE_TOLERANCE (default 1000000000000000000),
     EX68_BATCH_ID (for cancel; required), EX68_MIN_WETH_OUT (default 1),
     BROADCAST_RPC_URL (default REDACTED private Flashbots Protect),
     CONFIRM_BROADCAST=YES_BROADCAST_EX68 (required for --broadcast),
     FORK_URL (test-only; run.sh sets it for --fork-sim; archive required at block 26682540).
USAGE
}
while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) MODE="dry-run" ;;
    --broadcast) MODE="broadcast" ;;
    --fork-sim) FORK_SIM=1 ;;
    --stage) shift; STAGE="${1:-}" ;;
    --help|-h) usage; exit 0 ;;
    *) echo "ABORT: unknown argument $1" >&2; usage >&2; exit 2 ;;
  esac
  shift
done
case "$STAGE" in queue|cancel|sell) ;; *) echo "ABORT: EX68_STAGE must be queue, cancel, or sell" >&2; exit 2;; esac
: "${RPC_URL:?ABORT: export RPC_URL (Ethereum mainnet read RPC)}"
BROADCAST_RPC_URL="${BROADCAST_RPC_URL:-REDACTED}"

CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL" 2>/dev/null || true)"
[ "$CHAIN_ID" = "1" ] || { echo "ABORT: chain-id=$CHAIN_ID expected 1 (Ethereum mainnet)" >&2; exit 1; }
BLOCK="$(cast block-number --rpc-url "$RPC_URL")"
BASEFEE="$(cast block latest --field baseFeePerGas --rpc-url "$RPC_URL" 2>/dev/null | awk '{print $1}')"

EVE="0x8FE6A43672fCa70d41e112B8426387665fD061EC"
WETH="0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2"
AMM="0x42c618D9457BE7cb3b836F7FD3332E2800C48a8b"
EXIT_QUEUE="0x70E284502e99e150Fde1C07B4E8171ffc365423c"
SM="0x94916ab93C669E7c734f844dB019Ce9449a3b5C9"
WHITELIST="0x225B517a68A869020D99F51fFf0Ab43D47Ce3B48"
POOL="0xf903C84644be2FEf2dff7D72972025B26526f0f4"
FEED="0x5f4eC3Df9cbd43714FE2740f5E3616155c5b8419"
EXPECTED_EQ_IMPL="0x05ad32e2deeec1acc6c5ea2648e797bad0fef846"
EVE_HASH="0x4bfb986fd151490ee9d2b4b16a9adfdb3b7a9d0ec1e05aba6ce4eba83b6fd279"
AMM_HASH="0x93f751acafe2bc50491a2ce39be7b6fa4508c75177f68b527ceb78e53fdc1be6"
POOL_HASH="0x3691b45c8963b2a2b49e058b8b17653f162bd81b3753dc90900ea87d19732894"
EQ_IMPL_HASH="0x94d1bb6062ca211bd496da5147d468abf56340913698616193d29f71c4cbe184"
PROXY_HASH="0x996bdc579d39a1f514f7f7b639b3e4b52eded2fb777b4a883c91748f61500748"
IMPL_SLOT="0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc"

for pair in "$EVE:$EVE_HASH" "$AMM:$AMM_HASH" "$POOL:$POOL_HASH" "$EXIT_QUEUE:$PROXY_HASH"; do
  a="${pair%%:*}"; h="${pair##*:}"
  got="$(cast keccak "$(cast code "$a" --rpc-url "$RPC_URL")")"
  [ "$got" = "$h" ] || { echo "ABORT: codehash mismatch at $a got=$got expected=$h" >&2; exit 1; }
done
IMPL_WORD="$(cast storage "$EXIT_QUEUE" "$IMPL_SLOT" --rpc-url "$RPC_URL" | tr -d '\n')"
IMPL="0x${IMPL_WORD: -40}"
[ "$IMPL" = "$EXPECTED_EQ_IMPL" ] || { echo "ABORT: ExitQueue implementation slot=$IMPL expected=$EXPECTED_EQ_IMPL (upgrade deployed?)" >&2; exit 1; }
IMPL_HASH_GOT="$(cast keccak "$(cast code "$IMPL" --rpc-url "$RPC_URL")")"
[ "$IMPL_HASH_GOT" = "$EQ_IMPL_HASH" ] || { echo "ABORT: ExitQueue impl codehash=$IMPL_HASH_GOT expected=$EQ_IMPL_HASH" >&2; exit 1; }

json_get() { python3 -c "import json,sys; a=json.load(sys.stdin); v=$1; print(str(v).lower() if isinstance(v,bool) else v)"; }
call_json() { cast call "$1" "$2" "${@:3}" --rpc-url "$RPC_URL" --json; }

EQ_VERSION="$(call_json "$EXIT_QUEUE" "version()(string)" | json_get "a[0]")"
[ "$EQ_VERSION" = "1.0.0" ] || { echo "ABORT: ExitQueue version=$EQ_VERSION expected 1.0.0 (G1 fix deployed?)" >&2; exit 1; }
EQ_CUR="$(call_json "$EXIT_QUEUE" "currentBatchId()(uint256)" | json_get "a[0]")"
EQ_SCAN="$(call_json "$EXIT_QUEUE" "liveScanFromBatchId()(uint256)" | json_get "a[0]")"
OFFSETS="$(call_json "$EXIT_QUEUE" "liveRedemptionOffsets()(uint256,uint256)")"
EQ_LIAB="$(json_get "a[0]" <<< "$OFFSETS")"
EQ_ESC="$(json_get "a[1]" <<< "$OFFSETS")"
EQ_MAX_TIME="$(call_json "$EXIT_QUEUE" "MAX_BATCH_PROCESSING_TIME()(uint256)" | json_get "a[0]")"
BATCH_JSON="$(call_json "$EXIT_QUEUE" "batchInfo(uint256)(bool,uint256,uint256,uint256,uint256)" "$EQ_CUR")"
B_CAN="$(json_get "a[0]" <<< "$BATCH_JSON")"
B_TOKENS="$(json_get "a[2]" <<< "$BATCH_JSON")"
B_CREATED="$(json_get "a[3]" <<< "$BATCH_JSON")"
B_PRICED="$(json_get "a[4]" <<< "$BATCH_JSON")"
EQ_PAUSED="$(call_json "$EXIT_QUEUE" "paused()(bool)" | json_get "a[0]")"
[ "$EQ_PAUSED" = "false" ] || { echo "ABORT: ExitQueue paused" >&2; exit 1; }

AMM_BASE="$(call_json "$AMM" "eveBasePriceInETH()(uint256)" | json_get "a[0]")"
AMM_PREM="$(call_json "$AMM" "evePremiumPriceInETH()(uint256)" | json_get "a[0]")"
AMM_FREE="$(call_json "$AMM" "freeBalance()(uint256)" | json_get "a[0]")"
AMM_LOCKED="$(call_json "$AMM" "lockedForClaims()(uint256)" | json_get "a[0]")"
AMM_MINBATCH="$(call_json "$AMM" "minBatchExitETH()(uint256)" | json_get "a[0]")"
AMM_PAUSED="$(call_json "$AMM" "paused()(bool)" | json_get "a[0]")"
[ "$AMM_PAUSED" = "false" ] || { echo "ABORT: AMM paused" >&2; exit 1; }
NAV="$(call_json "$SM" "totalNAVInETH()(uint256)" | json_get "a[0]")"
STRATS="$(call_json "$SM" "strategies()(address[])" | json_get "len(a[0]) if isinstance(a[0],list) else len(a)")"
SUPPLY="$(call_json "$EVE" "totalSupply()(uint256)" | json_get "a[0]")"
EVE_POOL_BAL="$(call_json "$EVE" "balanceOf(address)(uint256)" "$POOL" | json_get "a[0]")"
WETH_POOL_BAL="$(call_json "$WETH" "balanceOf(address)(uint256)" "$POOL" | json_get "a[0]")"
SLOT0="$(call_json "$POOL" "slot0()(uint160,int24,uint16,uint16,uint16,uint8,bool)")"
SQRT_P="$(json_get "a[0]" <<< "$SLOT0")"
TICK="$(json_get "a[1]" <<< "$SLOT0")"
POOL_LIQ="$(call_json "$POOL" "liquidity()(uint128)" | json_get "a[0]")"
WL_DISABLED="$(call_json "$WHITELIST" "disabled()(bool)" | json_get "a[0]")"
FEED_JSON="$(call_json "$FEED" "latestRoundData()(uint80,int256,uint256,uint256,uint80)")"
ETH_USD8="$(json_get "a[1]" <<< "$FEED_JSON")"
WETH_IN="${EX68_WETH_IN:-200000000000000000}"
QUEUE_BPS="${EX68_QUEUE_BPS:-5000}"
BATCH_ID="${EX68_BATCH_ID:-0}"

echo "EX-68 preflight"
echo "  chain_id=1 block=$BLOCK basefee_wei=${BASEFEE:-unknown}"
echo "  ExitQueue=$EXIT_QUEUE version=$EQ_VERSION impl=$IMPL"
echo "  currentBatchId=$EQ_CUR liveScanFrom=$EQ_SCAN liveOffsets=($EQ_LIAB,$EQ_ESC) MAX_BATCH_PROCESSING_TIME=$EQ_MAX_TIME"
echo "  currentBatch: canBeProcessed=$B_CAN tokens=$B_TOKENS createdAt=$B_CREATED pricedAt=$B_PRICED"
echo "  AMM=$AMM base=$AMM_BASE premium=$AMM_PREM freeBalance=$AMM_FREE lockedForClaims=$AMM_LOCKED minBatch=$AMM_MINBATCH"
echo "  StrategyManager NAV=$NAV wei strategies=$STRATS; EVE totalSupply=$SUPPLY"
echo "  EVE/WETH pool=$POOL liquidity=$POOL_LIQ tick=$TICK sqrtP=$SQRT_P balances=$EVE_POOL_BAL EVE / $WETH_POOL_BAL WETH"
echo "  whitelist disabled=$WL_DISABLED (enter() gated; DEX exit path permissionless) eth_usd=${ETH_USD8}e-8"
python3 - "$NAV" "$SUPPLY" "$AMM_BASE" "$ETH_USD8" "$EVE_POOL_BAL" "$WETH_POOL_BAL" "$SQRT_P" <<'PY'
import sys
nav,supply,base,eth8,ep,wp,sqrtp=map(int,sys.argv[1:])
eth=eth8/1e8
base_usd=base/1e18*eth
# V3 token0=EVE token1=WETH spot = (sqrtP/2^96)^2
spot=(sqrtp/2**96)**2
print(f"  base price = {base/1e18:.9f} ETH = ${base_usd:.4f}/EVE; TVL = {nav/1e18:.6f} ETH = ${nav/1e18*eth:.2f}")
print(f"  pool V3 spot = {spot:.9f} WETH/EVE = ${spot*eth:.4f}/EVE; pool balances ~ {ep/1e18:.2f} EVE / {wp/1e18:.6f} WETH")
print("  formula |ΔP| = E*|N0-N1|/(S*(S-E)) (P_lapse - P_in = E*(N0-N1)/(S*(S-E))); with live S=10942.49 EVE, E=128 EVE, ~3.55% NAV drop -> step ~0.000297 ETH/EVE; 128 EVE held step gain ~0.000038 ETH (~$0.056) gross, below gas.")
print(f"  max public EVE acquisition ~0.2-1 WETH; conditional step gain is dust and requires keeper-lapse + NAV move; not triggerable permissionlessly.")
print("  WARNING: verdict is NO-GO (no live priced batch; keeper processes in minutes; conditional net < gas; 3-day gate).")
PY

case "$STAGE" in
  queue)
    python3 - "$WETH_IN" "$QUEUE_BPS" <<'PY'
import sys
w,bps=int(sys.argv[1]),int(sys.argv[2])
if w<=0 or w>10**18: raise SystemExit("ABORT: EX68_WETH_IN outside (0,1e18] guard")
if bps<=0 or bps>10000: raise SystemExit("ABORT: EX68_QUEUE_BPS outside (0,10000]")
print(f"  queue preflight: WETH_IN={w} wei queueBps={bps} freeBalance={0 if True else 0}")
PY
    [ "$AMM_FREE" = "0" ] || { echo "ABORT: AMM freeBalance=$AMM_FREE != 0: exit would settle immediately, not queue" >&2; exit 1; }
    [ "$POOL_LIQ" != "0" ] && [ "$EVE_POOL_BAL" != "0" ] || { echo "ABORT: EVE/WETH pool has no liquidity" >&2; exit 1; }
    ;;
  cancel)
    [ "$BATCH_ID" != "0" ] || { echo "ABORT: set EX68_BATCH_ID for --stage cancel" >&2; exit 1; }
    if [ -z "${ATTACKER_ADDRESS:-}" ]; then
      if [ -n "${PRIVATE_KEY:-}" ]; then ATTACKER_ADDRESS="$(cast wallet address --private-key "$PRIVATE_KEY")"; else echo "ABORT: set ATTACKER_ADDRESS or PRIVATE_KEY for cancel preflight" >&2; exit 1; fi
    fi
    REQ_JSON="$(call_json "$EXIT_QUEUE" "requestInfo(uint256,address)(bool,bool,uint256,uint256,uint256)" "$BATCH_ID" "$ATTACKER_ADDRESS")"
    R_PROC="$(json_get "a[0]" <<< "$REQ_JSON")"
    R_TOK="$(json_get "a[3]" <<< "$REQ_JSON")"
    if [ "$R_TOK" = "0" ] && [ "$MODE" = "dry-run" ]; then echo "  cancel preflight: no queued request for $ATTACKER_ADDRESS in batch $BATCH_ID; skipping forge simulation"; exit 0; fi
    python3 - "$R_PROC" "$R_TOK" <<'PY'
import sys
proc,tok=sys.argv[1],int(sys.argv[2])
if proc=="true": raise SystemExit("ABORT: request already processed")
if tok<=0: raise SystemExit("ABORT: no tokens in request")
print(f"  cancel preflight: request tokens={tok} processed={proc}")
PY
    BI_JSON="$(call_json "$EXIT_QUEUE" "batchInfo(uint256)(bool,uint256,uint256,uint256,uint256)" "$BATCH_ID")"
    python3 - "$BI_JSON" "$EQ_MAX_TIME" <<'PY'
import json,sys,time
a=json.loads(sys.argv[1]); mt=int(sys.argv[2]); can=bool(a[0]); priced=int(a[4]); now=int(time.time())
if can and (now-priced)<=mt:
    raise SystemExit(f"ABORT: batch priced inside 3d window (pricedAt={priced}); cannot cancel until >pricedAt+{mt}")
print(f"  cancel allowed: canBeProcessed={can} pricedAt={priced} (unpriced or expired escape hatch)")
PY
    ;;
  sell)
    if [ -z "${ATTACKER_ADDRESS:-}" ]; then
      if [ -n "${PRIVATE_KEY:-}" ]; then ATTACKER_ADDRESS="$(cast wallet address --private-key "$PRIVATE_KEY")"; else echo "ABORT: set ATTACKER_ADDRESS or PRIVATE_KEY for sell preflight" >&2; exit 1; fi
    fi
    EBAL="$(call_json "$EVE" "balanceOf(address)(uint256)" "$ATTACKER_ADDRESS" | json_get "a[0]")"
    if [ "$EBAL" = "0" ] && [ "$MODE" = "dry-run" ]; then echo "  sell preflight: no EVE balance for $ATTACKER_ADDRESS; skipping forge simulation"; exit 0; fi
    [ "$EBAL" != "0" ] || { echo "ABORT: no EVE to sell" >&2; exit 1; }
    echo "  sell preflight: EVE balance=$EBAL"
    ;;
esac

if [ "$FORK_SIM" = "1" ]; then
  echo "Running local fork simulation at block 26682540 (no broadcast; archive RPC required)..."
  FORK_URL="$RPC_URL" forge test --match-contract Ex68EverstratForkTest -vv
  exit $?
fi

if [ -z "${ATTACKER_ADDRESS:-}" ]; then
  if [ -n "${PRIVATE_KEY:-}" ]; then ATTACKER_ADDRESS="$(cast wallet address --private-key "$PRIVATE_KEY")"; else echo "ABORT: set ATTACKER_ADDRESS for dry-run" >&2; exit 1; fi
fi

if [ "$MODE" = "dry-run" ]; then
  echo "  mode=DRY_RUN (no transaction signed or broadcast)"
  DRY_RUN=1 EX68_STAGE="$STAGE" ATTACKER_ADDRESS="$ATTACKER_ADDRESS" EX68_WETH_IN="$WETH_IN" EX68_QUEUE_BPS="$QUEUE_BPS" EX68_BATCH_ID="$BATCH_ID" \
    forge script script/Ex68Everstrat.s.sol:EX68Everstrat --rpc-url "$RPC_URL" --skip-simulation -vvvv
  echo "DRY-RUN complete. No transaction broadcast."
  exit 0
fi

# Broadcast gates
[ "${CONFIRM_BROADCAST:-}" = "YES_BROADCAST_EX68" ] || { echo "ABORT: set CONFIRM_BROADCAST=YES_BROADCAST_EX68 to broadcast" >&2; exit 1; }
: "${PRIVATE_KEY:?ABORT: export PRIVATE_KEY locally for --broadcast (never put it in a file)}"
SENDER="$(cast wallet address --private-key "$PRIVATE_KEY")"
[ "$SENDER" = "$ATTACKER_ADDRESS" ] || { echo "ABORT: ATTACKER_ADDRESS ($ATTACKER_ADDRESS) != key sender ($SENDER)" >&2; exit 1; }
BC_CHAIN="$(cast chain-id --rpc-url "$BROADCAST_RPC_URL" 2>/dev/null || true)"
[ "$BC_CHAIN" = "1" ] || { echo "ABORT: BROADCAST_RPC_URL chain-id=$BC_CHAIN expected 1" >&2; exit 1; }
BAL="$(cast balance --rpc-url "$RPC_URL" "$SENDER" | awk '{print $1}')"
python3 - "$BAL" "$WETH_IN" "$STAGE" <<'PY'
import sys
bal,win,stage=int(sys.argv[1]),int(sys.argv[2]),sys.argv[3]
need = win + 10**16 if stage=="queue" else 10**16
if bal <= need:
    raise SystemExit(f"ABORT: sender ETH balance {bal} must exceed required {need} (cost+gas buffer)")
print(f"  sender balance={bal} wei; required>{need} wei")
PY
echo "  BROADCAST ENABLED chain=1 stage=$STAGE; private RPC=$BROADCAST_RPC_URL"
DRY_RUN=0 EX68_STAGE="$STAGE" ATTACKER_ADDRESS="$ATTACKER_ADDRESS" EX68_WETH_IN="$WETH_IN" EX68_QUEUE_BPS="$QUEUE_BPS" EX68_BATCH_ID="$BATCH_ID" \
  forge script script/Ex68Everstrat.s.sol:EX68Everstrat --rpc-url "$BROADCAST_RPC_URL" --broadcast -vvvv
echo "BROADCAST complete. Verify on https://etherscan.io/address/$EXIT_QUEUE and https://etherscan.io/address/$AMM"
