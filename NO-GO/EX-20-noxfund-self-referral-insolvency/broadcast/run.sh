#!/usr/bin/env bash
# EX-20 NoxFund BSC guarded driver.
# Default is DRY-RUN (no private key, no broadcast). Real broadcast requires BOTH:
#   --broadcast and CONFIRM_BROADCAST=YES_EX20_BSC
set -euo pipefail
cd "$(dirname "$0")"
is_lt() { python3 -c 'import sys; sys.exit(0 if int(sys.argv[1]) < int(sys.argv[2]) else 1)' "$1" "$2"; }
is_eq0() { python3 -c 'import sys; sys.exit(0 if int(sys.argv[1]) == 0 else 1)' "$1"; }


ACTION="${1:-sim}"
if [ $# -gt 0 ]; then shift; fi
BROADCAST=0
for a in "$@"; do
  case "$a" in
    --broadcast) BROADCAST=1 ;;
    --dry-run) BROADCAST=0 ;;
    --help|-h) echo "usage: RPC_URL=... ./run.sh [sim|enter|claim|exit|full] [--broadcast]"; exit 0 ;;
    *) echo "ABORT: unknown argument $a"; exit 2 ;;
  esac
done

: "${RPC_URL:?export RPC_URL=<BSC RPC URL>}"
EXPECTED_CHAIN_ID=56
CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
if [ "$CHAIN_ID" != "$EXPECTED_CHAIN_ID" ]; then
  echo "ABORT: RPC chain id $CHAIN_ID != expected $EXPECTED_CHAIN_ID"
  exit 1
fi

FUND=0x433830E36585bdACC840E1caB419C4211bBf13f5
USDT=0x55d398326f99059fF775485246999027B3197955
EXPECTED_CODEHASH=0x1c3f2083944a99cdbf933888721f499b287c2e69e740e5d79635400c4ee48d1b
CODE="$(cast code "$FUND" --rpc-url "$RPC_URL")"
HASH="$(cast keccak "$CODE")"
if [ "$HASH" != "$EXPECTED_CODEHASH" ]; then
  echo "ABORT: NoxFund bytecode hash changed: $HASH"
  exit 1
fi
INFO="$(cast call "$FUND" "contractInfo()(uint256,uint256,uint256,uint256,uint256,uint256,uint256)" --rpc-url "$RPC_URL")"
BAL="$(printf '%s\n' "$INFO" | awk 'NR==1{print $1}')"
AVAIL="$(printf '%s\n' "$INFO" | awk 'NR==2{print $1}')"
PENDING="$(printf '%s\n' "$INFO" | awk 'NR==3{print $1}')"
GDEP="$(printf '%s\n' "$INFO" | awk 'NR==4{print $1}')"
GWPRIN="$(printf '%s\n' "$INFO" | awk 'NR==6{print $1}')"
OUTSTANDING="$(python3 -c 'import sys; print(int(sys.argv[1])-int(sys.argv[2]))' "$GDEP" "$GWPRIN")"
LIAB="$(python3 -c 'import sys; print(int(sys.argv[1])+int(sys.argv[2]))' "$OUTSTANDING" "$PENDING")"
read -r BIG_AMOUNT TOTAL_NEED <<< "$(python3 -c 'import sys; a=int(sys.argv[1]); big=(a*1000)//925-10*10**18; print(big, big+7*10**18)' "$AVAIL")"
echo "Preflight OK: chain_id=$CHAIN_ID fund=$FUND codehash=$HASH balance=$BAL available=$AVAIL pendingRef=$PENDING outstandingPrincipal=$OUTSTANDING liabilities=$LIAB bigAmount=$BIG_AMOUNT totalNeeded=$TOTAL_NEED"

run_sim() {
  local fork_args=()
  if [ -n "${FORK_BLOCK:-}" ]; then fork_args=(--fork-block-number "$FORK_BLOCK"); fi
  forge script script/NoxFundBsc.s.sol:NoxFundBsc --rpc-url "$RPC_URL" "${fork_args[@]}" --sig "runFullSim()" -vv
}

if [ "$BROADCAST" != "1" ]; then
  if [ "${CONFIRM_BROADCAST:-}" = "YES_EX20_BSC" ]; then
    echo "DRY-RUN default: add --broadcast to send transactions (confirmation env is set but not sufficient alone)."
  fi
  run_sim
  echo "DRY-RUN complete. No transaction was signed or broadcast."
  exit 0
fi

if [ "${CONFIRM_BROADCAST:-}" != "YES_EX20_BSC" ]; then
  echo "ABORT: real broadcast requires CONFIRM_BROADCAST=YES_EX20_BSC"
  exit 1
fi
: "${PRIVATE_KEY:?export PRIVATE_KEY=<your funded BSC EOA private key>}"
SENDER="$(cast wallet address --private-key "${PRIVATE_KEY}")"
SENDER_USDT="$(cast call "$USDT" "balanceOf(address)(uint256)" "$SENDER" --rpc-url "$RPC_URL" | awk '{print $1}')"
if is_lt "$SENDER_USDT" "$TOTAL_NEED"; then
  echo "ABORT: sender $SENDER has $SENDER_USDT raw BSC USDT, needs $TOTAL_NEED"
  exit 1
fi
SENDER_BNB="$(cast balance "$SENDER" --rpc-url "$RPC_URL")"
if is_eq0 "$SENDER_BNB"; then
  echo "ABORT: sender $SENDER has zero BNB for gas"
  exit 1
fi
echo "Broadcast preflight OK: sender=$SENDER usdt_raw=$SENDER_USDT bnb_wei=$SENDER_BNB"

# Frozen-state simulation must pass before broadcasting (it does not model future withdrawals - see report risk).
run_sim

EXEC_TMP="/tmp/opencode_ex20_executor.txt"
TS_TMP="/tmp/opencode_ex20_enter_ts.txt"
BIG_TMP="/tmp/opencode_ex20_big_amount.txt"

do_enter() {
  local out
  out="$(forge script script/NoxFundBsc.s.sol:NoxFundBsc --rpc-url "$RPC_URL" --sig "runEnter()" --broadcast --slow -vv 2>&1)"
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
  local big
  big="$(printf '%s\n' "$out" | sed -n 's/.*ENTER_BIG_AMOUNT[[:space:]]*\([0-9][0-9]*\).*/\1/p' | tail -1)"
  printf '%s\n' "${big:-$BIG_AMOUNT}" > "$BIG_TMP"
  echo "ENTER_OK executor=$exec_addr entered_ts=$ts big=$big (saved to $EXEC_TMP / $TS_TMP / $BIG_TMP)"
}

resolve_exec() {
  local exec_addr="${EXECUTOR_ADDRESS:-}"
  if [ -z "$exec_addr" ] && [ -f "$EXEC_TMP" ]; then exec_addr="$(cat "$EXEC_TMP")"; fi
  if [ -z "$exec_addr" ]; then echo "ABORT: set EXECUTOR_ADDRESS (or run enter first)"; exit 1; fi
  printf '%s\n' "$exec_addr"
}

do_claim() {
  local exec_addr
  exec_addr="$(resolve_exec)"
  export EXECUTOR_ADDRESS="$exec_addr"
  echo "Claim preflight: executor=$exec_addr"
  forge script script/NoxFundBsc.s.sol:NoxFundBsc --rpc-url "$RPC_URL" --sig "runClaimROI()" --broadcast --slow -vv
}

do_exit() {
  local exec_addr
  exec_addr="$(resolve_exec)"
  export EXECUTOR_ADDRESS="$exec_addr"
  local entered_at
  entered_at="$(cast call "$exec_addr" "enteredAt()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')"
  if [ "$entered_at" = "0" ]; then echo "ABORT: executor enteredAt=0 (enter not executed)"; exit 1; fi
  local big
  big="$(cast call "$exec_addr" "bigDeposit()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')"
  local actor7
  actor7="$(cast call "$exec_addr" "act(uint256)(address)" 7 --rpc-url "$RPC_URL" | awk '{print $1}')"
  local remaining
  remaining="$(cast call "$FUND" "timeUntilUnlock(address,uint256)(uint256)" "$actor7" 0 --rpc-url "$RPC_URL" | awk '{print $1}')"
  local now
  now="$(cast block latest --rpc-url "$RPC_URL" --json | jq -r '.timestamp')"
  now="$(cast --to-dec "$now")"
  if [ "$now" -lt $((entered_at + 3888000)) ] || [ "$remaining" != "0" ]; then
    local unlock_ts=$((entered_at + 3888000))
    echo "ABORT: 45-day principal lock not mature. now=$now unlock_at=$unlock_ts remaining_seconds=$remaining"
    exit 1
  fi
  local avail
  avail="$(cast call "$FUND" "contractInfo()(uint256,uint256,uint256,uint256,uint256,uint256,uint256)" --rpc-url "$RPC_URL" | awk 'NR==2{print $1}')"
  if is_lt "$avail" "$big"; then
    echo "ABORT: pool available ($avail) < big principal ($big); principal cannot be withdrawn"
    exit 1
  fi
  local roi
  roi="$(cast call "$FUND" "pendingROI(address,uint256)(uint256,uint256)" "$actor7" 0 --rpc-url "$RPC_URL" | awk 'NR==1{print $1}')"
  local full
  full="$(python3 -c 'import sys; print(int(sys.argv[1])+int(sys.argv[2]))' "$big" "$roi")"
  if is_lt "$avail" "$full"; then
    echo "WARNING: available ($avail) < principal+ROI ($full); withdrawPrincipal will pay principal and preserve unpaid ROI."
  fi
  echo "Exit preflight: executor=$exec_addr big=$big roi=$roi available=$avail entered_at=$entered_at unlock_at=$((entered_at + 3888000))"
  forge script script/NoxFundBsc.s.sol:NoxFundBsc --rpc-url "$RPC_URL" --sig "runExit()" --broadcast --slow -vv
}

case "$ACTION" in
  sim) run_sim ;;
  enter) do_enter ;;
  claim) do_claim ;;
  exit) do_exit ;;
  full) do_enter ;;  # 'full' cannot bypass the 45-day wait; run exit after maturity
  *) echo "ABORT: unknown action $ACTION (use sim|enter|claim|exit)"; exit 2 ;;
esac
