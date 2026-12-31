#!/usr/bin/env bash
# EX-19 SHPRD Arbitrum guarded driver.
# Default is DRY-RUN (no private key, no broadcast). Real broadcast requires BOTH:
#   --broadcast and CONFIRM_BROADCAST=YES_EX19_ARBITRUM
set -euo pipefail
cd "$(dirname "$0")"

ACTION="${1:-sim}"
if [ $# -gt 0 ]; then shift; fi
BROADCAST=0
for a in "$@"; do
  case "$a" in
    --broadcast) BROADCAST=1 ;;
    --dry-run) BROADCAST=0 ;;
    --help|-h) echo "usage: RPC_URL=... ./run.sh [sim|enter|exit|full] [--broadcast]"; exit 0 ;;
    *) echo "ABORT: unknown argument $a"; exit 2 ;;
  esac
done

: "${RPC_URL:?export RPC_URL=<Arbitrum One RPC URL>}"
EXPECTED_CHAIN_ID=42161
CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
if [ "$CHAIN_ID" != "$EXPECTED_CHAIN_ID" ]; then
  echo "ABORT: RPC chain id $CHAIN_ID != expected $EXPECTED_CHAIN_ID"
  exit 1
fi

VAULT=0x963DB1F54b9C2a72B9441d188BdB9A6A20764117
SHARE=0xdb89a5c7bCfa867e3a3F28E8E34226F7B9da3A0D
USDC=0xaf88d065e77c8cC2239327C5EDb3A432268e5831
FEED=0x0411D28c94d85A36bC72Cb0f875dfA8371D8fFfF
EXPECTED_VAULT_HASH=0x78db4f684b5afc7a7ed13ba65060ffaa49944072e309ef7fe55bfcd32204d50f
AMOUNT_USDC="${AMOUNT_USDC:-150000000}"
MIN_FINAL_USDC_RAW="${MIN_FINAL_USDC_RAW:-$AMOUNT_USDC}"
export AMOUNT_USDC MIN_FINAL_USDC_RAW

VAULT_CODE="$(cast code "$VAULT" --rpc-url "$RPC_URL")"
VAULT_HASH="$(cast keccak "$VAULT_CODE")"
if [ "$VAULT_HASH" != "$EXPECTED_VAULT_HASH" ]; then
  echo "ABORT: vault bytecode hash changed: $VAULT_HASH"
  exit 1
fi
FEED_PRICE="$(cast call "$VAULT" "getLatestPrice(address)(uint256)" "$FEED" --rpc-url "$RPC_URL" | awk '{print $1}')"
if [ "$FEED_PRICE" -le 100500000 ]; then
  echo "ABORT: LUSD oracle premium gone (feed=$FEED_PRICE <= 100500000)"
  exit 1
fi
cast call "$VAULT" "getVaultStatus()(uint256[],uint256,uint256)" --rpc-url "$RPC_URL" >/dev/null
echo "Preflight OK: chain_id=$CHAIN_ID vault=$VAULT codehash=$VAULT_HASH LUSD_feed_8d=$FEED_PRICE amount_usdc_raw=$AMOUNT_USDC min_final_usdc_raw=$MIN_FINAL_USDC_RAW"

run_sim() {
  local fork_args=()
  if [ -n "${FORK_BLOCK:-}" ]; then fork_args=(--fork-block-number "$FORK_BLOCK"); fi
  forge script script/ShprdArb.s.sol:ShprdArb --rpc-url "$RPC_URL" "${fork_args[@]}" --sig "runFullSim()" -vv
}

if [ "$BROADCAST" != "1" ]; then
  if [ "${CONFIRM_BROADCAST:-}" = "YES_EX19_ARBITRUM" ]; then
    echo "DRY-RUN default: add --broadcast to send transactions (confirmation env is set but not sufficient alone)."
  fi
  run_sim
  echo "DRY-RUN complete. No transaction was signed or broadcast."
  exit 0
fi

if [ "${CONFIRM_BROADCAST:-}" != "YES_EX19_ARBITRUM" ]; then
  echo "ABORT: real broadcast requires CONFIRM_BROADCAST=YES_EX19_ARBITRUM"
  exit 1
fi
: "${PRIVATE_KEY:?export PRIVATE_KEY=<your funded Arbitrum EOA private key>}"
SENDER="$(cast wallet address --private-key "${PRIVATE_KEY}")"
SENDER_USDC="$(cast call "$USDC" "balanceOf(address)(uint256)" "$SENDER" --rpc-url "$RPC_URL" | awk '{print $1}')"
if [ "$SENDER_USDC" -lt "$AMOUNT_USDC" ]; then
  echo "ABORT: sender $SENDER has $SENDER_USDC raw USDC, needs $AMOUNT_USDC"
  exit 1
fi
SENDER_ETH="$(cast balance "$SENDER" --rpc-url "$RPC_URL")"
if [ "$SENDER_ETH" = "0" ]; then
  echo "ABORT: sender $SENDER has zero ETH for gas"
  exit 1
fi
echo "Broadcast preflight OK: sender=$SENDER usdc_raw=$SENDER_USDC eth_wei=$SENDER_ETH"

# Always simulate the full cycle first; abort if it would not return principal.
run_sim

EXEC_TMP="/tmp/opencode_ex19_executor.txt"
TS_TMP="/tmp/opencode_ex19_enter_ts.txt"

wait_next_timestamp() {
  local prev="${1:-}"
  if [ -z "$prev" ]; then
    prev="$(cast block latest --rpc-url "$RPC_URL" --json | jq -r '.timestamp')"
    prev="$(cast --to-dec "$prev")"
  fi
  for i in $(seq 1 60); do
    local cur
    cur="$(cast block latest --rpc-url "$RPC_URL" --json | jq -r '.timestamp')"
    cur="$(cast --to-dec "$cur")"
    if [ "$cur" -gt "$prev" ]; then
      echo "Timestamp advanced: $prev -> $cur"
      return 0
    fi
    sleep 1
  done
  echo "ABORT: block timestamp did not advance past $prev within 60s"
  return 1
}

do_enter() {
  local out
  out="$(forge script script/ShprdArb.s.sol:ShprdArb --rpc-url "$RPC_URL" --sig "runEnter()" --broadcast --slow -vv 2>&1)"
  printf '%s\n' "$out"
  local exec_addr
  exec_addr="$(printf '%s\n' "$out" | sed -n 's/.*EXECUTOR_ADDRESS[[:space:]]*\(0x[0-9a-fA-F]\{40\}\).*/\1/p' | tail -1)"
  if [ -z "$exec_addr" ]; then
    echo "ABORT: could not parse EXECUTOR_ADDRESS from enter output"
    exit 1
  fi
  printf '%s\n' "$exec_addr" > "$EXEC_TMP"
  local ts
  ts="$(cast block latest --rpc-url "$RPC_URL" --json | jq -r '.timestamp')"
  ts="$(cast --to-dec "$ts")"
  printf '%s\n' "$ts" > "$TS_TMP"
  echo "ENTER_OK executor=$exec_addr executor_ts=$ts (saved to $EXEC_TMP / $TS_TMP)"
}

do_exit() {
  local exec_addr="${EXECUTOR_ADDRESS:-}"
  if [ -z "$exec_addr" ] && [ -f "$EXEC_TMP" ]; then exec_addr="$(cat "$EXEC_TMP")"; fi
  if [ -z "$exec_addr" ]; then
    echo "ABORT: set EXECUTOR_ADDRESS (or run enter first in this shell)"
    exit 1
  fi
  export EXECUTOR_ADDRESS="$exec_addr"
  local enter_ts="${ENTER_TIMESTAMP:-}"
  if [ -z "$enter_ts" ] && [ -f "$TS_TMP" ]; then enter_ts="$(cat "$TS_TMP")"; fi
  if [ -n "$enter_ts" ]; then
    export ENTER_TIMESTAMP="$enter_ts"
    wait_next_timestamp "$enter_ts"
  else
    sleep 2
  fi
  local shares
  shares="$(cast call "$SHARE" "balanceOf(address)(uint256)" "$exec_addr" --rpc-url "$RPC_URL" | awk '{print $1}')"
  if [ "$shares" = "0" ]; then
    echo "ABORT: executor holds zero SHARE; nothing to redeem"
    exit 1
  fi
  echo "Exit preflight: executor=$exec_addr shares=$shares enter_ts=${enter_ts:-unset}"
  forge script script/ShprdArb.s.sol:ShprdArb --rpc-url "$RPC_URL" --sig "runExit()" --broadcast --slow -vv
}

case "$ACTION" in
  sim) run_sim ;;
  enter) do_enter ;;
  exit) do_exit ;;
  full) do_enter; do_exit ;;
  *) echo "ABORT: unknown action $ACTION (use sim|enter|exit|full)"; exit 2 ;;
esac
