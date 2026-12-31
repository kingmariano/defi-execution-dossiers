#!/usr/bin/env bash
# EX-52 Bunni v1 first-depositor — guarded wrapper (Ethereum mainnet chain id 1).
# VERDICT: NO-GO (no_go). Default mode is read-only preflight + fork tests.
# Never put key material or key-bearing RPC URLs in a file. Export RPC_URL and
# PRIVATE_KEY in env only.
set -euo pipefail
cd "$(dirname "$0")"

RPC_URL_EFF="${RPC_URL:-${ETH_RPC_URL:-}}"
if [ -z "$RPC_URL_EFF" ]; then
  echo "ABORT: set RPC_URL (or ETH_RPC_URL) to an Ethereum mainnet archive RPC." >&2
  exit 1
fi

HUB=0xb5087F95643A9a4069471A28d32C569D9bd57fE4
HUB_HASH=0xdbdf3c2cae70d920fdc1bfc5a216666531effacc69dbf986cc7097bbf9749c7e
SAFE=0x9a8FEe232DCF73060Af348a1B62Cdb0a19852d13
PIN_BLOCK="${PIN_BLOCK:-26682715}"
MODE="${1:---dry-run}"

preflight() {
  echo "== EX-52 Bunni v1 preflight (read-only) =="
  local chain head_json head ts_hex ts now age hash owner pf
  chain=$(cast chain-id --rpc-url "$RPC_URL_EFF")
  if [ "$chain" != "1" ]; then echo "ABORT: chain id $chain != 1 (Ethereum mainnet)" >&2; exit 1; fi
  head_json=$(cast rpc eth_getBlockByNumber latest false --rpc-url "$RPC_URL_EFF")
  head=$(cast block-number --rpc-url "$RPC_URL_EFF")
  ts_hex=$(echo "$head_json" | jq -r .timestamp)
  ts=$((ts_hex)); now=$(date +%s); age=$((now - ts))
  echo "chain_id=1 head_block=$head head_timestamp=$ts age_s=$age"
  if [ "$age" -gt 600 ]; then echo "ABORT: head is stale (${age}s old); wrong chain/rpc?" >&2; exit 1; fi

  hash=$(cast keccak "$(cast code "$HUB" --rpc-url "$RPC_URL_EFF")")
  if [ "$hash" != "$HUB_HASH" ]; then echo "ABORT: BunniHub codehash changed: $hash" >&2; exit 1; fi
  echo "BunniHub codehash OK ($HUB_HASH)"
  owner=$(cast call "$HUB" "owner()(address)" --rpc-url "$RPC_URL_EFF" | awk '{print $1}')
  pf=$(cast call "$HUB" "protocolFee()(uint256)" --rpc-url "$RPC_URL_EFF" | awk '{print $1}')
  echo "owner=$owner protocolFee=$pf"
  [ "$owner" = "$SAFE" ] || { echo "ABORT: owner changed" >&2; exit 1; }
  echo "Safe threshold=$(cast call "$SAFE" 'getThreshold()(uint256)' --rpc-url "$RPC_URL_EFF" | awk '{print $1}')"
  echo "NOTE: NO-GO. No victim deposit exists; trigger cannot be manufactured permissionlessly."
  echo "If NO-GO override is used, FUND_USDC/FUND_WETH/SEED_USDC/SEED_WETH/DONATION_LIQUIDITY are required for STAGE=arm."
}

case "$MODE" in
  --dry-run)
    preflight
    echo "[dry-run] Running fork verification at pinned block $PIN_BLOCK (no broadcast)"
    FOUNDRY_OUT="${FOUNDRY_OUT:-/tmp/ex52_bunni_out}" \
    FOUNDRY_CACHE_PATH="${FOUNDRY_CACHE_PATH:-/tmp/ex52_bunni_cache}" \
    forge test --fork-url "$RPC_URL_EFF" --fork-block-number "$PIN_BLOCK" --match-path test/BunniFork.t.sol -vv
    echo "DRY-RUN COMPLETE. EX-52 is NO-GO: do not broadcast without an observed victim deposit and CONFIRM_NO_GO_OVERRIDE=YES."
    ;;
  --broadcast)
    : "${PRIVATE_KEY:?set PRIVATE_KEY in env only (never commit)}"
    [ "${CONFIRM_BROADCAST:-NO}" = "YES" ] || { echo "ABORT: set CONFIRM_BROADCAST=YES to broadcast" >&2; exit 1; }
    [ "${CONFIRM_NO_GO_OVERRIDE:-NO}" = "YES" ] || { echo "ABORT: EX-52 is NO-GO; set CONFIRM_NO_GO_OVERRIDE=YES only after an observed victim deposit and accepting victim-gated risk" >&2; exit 1; }
    preflight
    STAGE="${STAGE:-arm}"
    echo "[LIVE] broadcasting BunniFirstDepositor STAGE=$STAGE via RPC_URL; prefer submit.sh for Flashbots Protect/MEV Blocker private routing."
    read -r -p "Type BROADCAST to continue: " ok
    [ "$ok" = "BROADCAST" ] || { echo "aborted"; exit 1; }
    STAGE="$STAGE" forge script script/BunniFirstDepositor.s.sol:BunniFirstDepositorScript \
      --rpc-url "$RPC_URL_EFF" --broadcast -vvvv
    ;;
  *)
    echo "usage: $0 [--dry-run|--broadcast]  (export RPC_URL; for broadcast also PRIVATE_KEY, STAGE=arm|harvest, gates, and arm params)" >&2
    exit 2
    ;;
esac
