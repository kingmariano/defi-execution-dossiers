#!/usr/bin/env bash
# EX-51 fan.fun duplicate-claim — guarded wrapper (HyperEVM chain id 999).
# VERDICT: NO-GO (no_go). Default mode is read-only preflight + fork tests.
# Never put key material or key-bearing RPC URLs in a file. Export RPC_URL and
# PRIVATE_KEY in env only.
set -euo pipefail
cd "$(dirname "$0")"

RPC_URL_EFF="${RPC_URL:-${HYPEREVM_RPC_URL:-}}"
if [ -z "$RPC_URL_EFF" ]; then
  echo "ABORT: set RPC_URL (or HYPEREVM_RPC_URL) to a HyperEVM mainnet RPC (chain id 999)." >&2
  exit 1
fi

KEYS=0x1Ce2521E11D1FF489BE872a4091fE423F4E4eA44
KEYS_HASH=0xfc5cbb91f4ea6230f6701e67725990200adb54657c708ce5241a8b488c6d9a54
CREATOR="${CREATOR:-0x3905F9b4022fD9cF379807645b5A3487b4F96566}"
FD113E=0xfd113e7c1BC7A5424b376842645096287C92FC6a
PIN_BLOCK="${PIN_BLOCK:-54541115}"
DUPLICATE_COUNT="${DUPLICATE_COUNT:-100}"
MIN_PROFIT_WEI="${MIN_PROFIT_WEI:-0}"
MODE="${1:---dry-run}"

preflight() {
  echo "== EX-51 fan.fun preflight (read-only) =="
  local chain head ts_hex ts now age hash code owner
  chain=$(cast chain-id --rpc-url "$RPC_URL_EFF")
  if [ "$chain" != "999" ]; then echo "ABORT: chain id $chain != 999 (HyperEVM)" >&2; exit 1; fi
  local head_json
  head_json=$(cast rpc eth_getBlockByNumber latest false --rpc-url "$RPC_URL_EFF")
  head=$(cast block-number --rpc-url "$RPC_URL_EFF")
  ts_hex=$(echo "$head_json" | jq -r .timestamp)
  ts=$((ts_hex))
  now=$(date +%s)
  age=$((now - ts))
  echo "chain_id=999 head_block=$head head_timestamp=$ts age_s=$age"
  if [ "$age" -gt 600 ]; then echo "ABORT: head is stale (${age}s old); wrong chain/rpc?" >&2; exit 1; fi

  code=$(cast code "$KEYS" --rpc-url "$RPC_URL_EFF")
  hash=$(cast keccak "$code")
  if [ "$hash" != "$KEYS_HASH" ]; then echo "ABORT: Keys codehash changed: $hash" >&2; exit 1; fi
  echo "Keys codehash OK ($KEYS_HASH)"

  owner=$(cast call "$KEYS" "owner()(address)" --rpc-url "$RPC_URL_EFF" | awk '{print $1}')
  echo "owner=$owner"
  [ "$owner" = "0x25b652a90eE7DB85a021b25Cb4F663D7bC1Cdd0e" ] || { echo "ABORT: owner changed" >&2; exit 1; }

  echo "fees: protocolFeePercent=$(cast call "$KEYS" 'protocolFeePercent()(uint256)' --rpc-url "$RPC_URL_EFF" | awk '{print $1}') decayProtocolFeePercent=$(cast call "$KEYS" 'decayProtocolFeePercent()(uint256)' --rpc-url "$RPC_URL_EFF" | awk '{print $1}') decaySubscriberFeePercent=$(cast call "$KEYS" 'decaySubscriberFeePercent()(uint256)' --rpc-url "$RPC_URL_EFF" | awk '{print $1}') period=$(cast call "$KEYS" 'PERIOD_DURATION()(uint256)' --rpc-url "$RPC_URL_EFF" | awk '{print $1}')"
  echo "creator=$CREATOR unlocked=$(cast call "$KEYS" 'unlockedBuys(address)(bool)' "$CREATOR" --rpc-url "$RPC_URL_EFF" | awk '{print $1}') totalSupply=$(cast call "$KEYS" 'totalSupplies(address)(uint256)' "$CREATOR" --rpc-url "$RPC_URL_EFF" | awk '{print $1}')"
  echo "creator subscriberInfo: $(cast call "$KEYS" 'subscriberInfo(address,address)(uint256,uint256)' "$CREATOR" "$CREATOR" --rpc-url "$RPC_URL_EFF" | tr '\n' ' ')"
  echo "fd113e subscriberInfo: $(cast call "$KEYS" 'subscriberInfo(address,address)(uint256,uint256)' "$CREATOR" "$FD113E" --rpc-url "$RPC_URL_EFF" | tr '\n' ' ')"
  echo "buy1: $(cast call "$KEYS" 'getBuyPriceAfterFee(address,uint256)(uint256,uint256)' "$CREATOR" 1 --rpc-url "$RPC_URL_EFF" | tr '\n' ' ')"
  echo "block gasLimit=$(echo "$head_json" | jq -r .gasLimit | xargs printf '%d') (current HyperEVM limit is 3,000,000; DUPLICATE_COUNT must keep claim gas below it)"
  echo "NOTE: NO-GO. Expected current net is < 5 USD and exit/bridge costs exceed it; do not broadcast."
}

case "$MODE" in
  --dry-run)
    preflight
    echo "[dry-run] Running fork verification at pinned block $PIN_BLOCK (no broadcast)"
    FOUNDRY_OUT="${FOUNDRY_OUT:-/tmp/ex51_fanfun_out}" \
    FOUNDRY_CACHE_PATH="${FOUNDRY_CACHE_PATH:-/tmp/ex51_fanfun_cache}" \
    forge test --fork-url "$RPC_URL_EFF" --fork-block-number "$PIN_BLOCK" --match-path test/FanFunFork.t.sol -vv
    echo "DRY-RUN COMPLETE. EX-51 is NO-GO: do not broadcast without CONFIRM_NO_GO_OVERRIDE=YES."
    ;;
  --broadcast)
    : "${PRIVATE_KEY:?set PRIVATE_KEY in env only (never commit)}"
    [ "${CONFIRM_BROADCAST:-NO}" = "YES" ] || { echo "ABORT: set CONFIRM_BROADCAST=YES to broadcast" >&2; exit 1; }
    [ "${CONFIRM_NO_GO_OVERRIDE:-NO}" = "YES" ] || { echo "ABORT: EX-51 is NO-GO; set CONFIRM_NO_GO_OVERRIDE=YES only if you accept the sub-$5 economics and gas/exit risk" >&2; exit 1; }
    preflight
    echo "[LIVE] broadcasting FanFunExploit script via RPC_URL (HyperEVM has no Flashbots/private mempool; prefer own/trusted sequencer RPC via submit.sh)."
    read -r -p "Type BROADCAST to continue: " ok
    [ "$ok" = "BROADCAST" ] || { echo "aborted"; exit 1; }
    CREATOR="$CREATOR" DUPLICATE_COUNT="$DUPLICATE_COUNT" MIN_PROFIT_WEI="$MIN_PROFIT_WEI" \
      forge script script/FanFunExploit.s.sol:FanFunExploitScript \
      --rpc-url "$RPC_URL_EFF" --broadcast -vvvv
    ;;
  *)
    echo "usage: $0 [--dry-run|--broadcast]  (export RPC_URL; for broadcast also PRIVATE_KEY, CONFIRM_BROADCAST=YES, CONFIRM_NO_GO_OVERRIDE=YES)" >&2
    exit 2
    ;;
esac
