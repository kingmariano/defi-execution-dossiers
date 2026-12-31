#!/usr/bin/env bash
# EX-183 ApplePie guarded runner. Default dry-run (local fork, no key, no broadcast).
# Broadcast requires --broadcast + CONFIRM_BROADCAST=YES_EX183_BSC + PRIVATE_KEY from env.
set -euo pipefail
gt() { python3 -c 'import sys; sys.exit(0 if int(sys.argv[1])>int(sys.argv[2]) else 1)' "$1" "$2"; }
cd "$(dirname "$0")"
ACTION="${1:-dry-run}"
if [ $# -gt 0 ]; then shift; fi
BROADCAST=0
for a in "$@"; do
  case "$a" in
    --broadcast) BROADCAST=1 ;;
    --dry-run) BROADCAST=0 ;;
    --help|-h) echo "usage: RPC_URL=... ./run.sh [dry-run|deposit|claim|exit] [--broadcast]"; exit 0 ;;
    *) echo "ABORT: unknown arg $a"; exit 2 ;;
  esac
done
RPC_URL="${RPC_URL:-https://bsc-dataseed.binance.org}"
STATE_FILE="${STATE_FILE:-/tmp/opencode_ex183_state.env}"
if [ -f "$STATE_FILE" ]; then set -a; . "$STATE_FILE"; set +a; fi
: "${ATTACK_VAULT:=${ATTACK_VAULT:-}}"
: "${REF_VAULT:=${REF_VAULT:-}}"
CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
[ "$CHAIN_ID" = "56" ] || { echo "ABORT: chain id $CHAIN_ID != 56"; exit 1; }
BUSD_OLD=0x80BA0231ef8264467B38A7858672eF17664e43aE
CAKE_CURRENT=0x4356c2d63e9376024e7E953e18cfC7125e643eE5
CAKE_OLD=0xE14Cfe7B3A155Ea27ED24A3301B1A061499C24c9
NATIVE_OLD=0xCB84B415bD61839d4AF48F2926aa05D4039429c2
BUSD=0xe9e7CEA3DedcA5984780Bafc599bD69ADd087D56
CAKE=0x0E09FaBB73Bd3Ade0a17ECC321fD13a19e81cE82
ROUTER=0x10ED43C718714eb63d5aA57B78B54704E256024E
BUSD_POOL="$(cast call $BUSD 'balanceOf(address)(uint256)' $BUSD_OLD --rpc-url "$RPC_URL" | awk '{print $1}')"
CAKE_POOL="$(cast call $CAKE 'balanceOf(address)(uint256)' $CAKE_CURRENT --rpc-url "$RPC_URL" | awk '{print $1}')"
CAKE_OLD_POOL="$(cast call $CAKE 'balanceOf(address)(uint256)' $CAKE_OLD --rpc-url "$RPC_URL" | awk '{print $1}')"
NATIVE_POOL="$(cast balance $NATIVE_OLD --rpc-url "$RPC_URL")"
for v in "$BUSD_POOL" "$CAKE_POOL" "$CAKE_OLD_POOL" "$NATIVE_POOL"; do gt "$v" 0 || { echo "ABORT: a target pool is empty"; exit 1; }; done
[ -n "$(cast code $ROUTER --rpc-url "$RPC_URL")" ] || { echo "ABORT: router missing"; exit 1; }
echo "Preflight OK chain=56 BUSD_OLD=$BUSD_POOL CAKE_CURRENT=$CAKE_POOL CAKE_OLD=$CAKE_OLD_POOL NATIVE_OLD=$NATIVE_POOL"
if [ "$BROADCAST" != "1" ]; then
  RPC_URL="$RPC_URL" forge test --match-path test/DryRun.t.sol -vv
  echo "DRY-RUN complete. No transaction was signed or broadcast."
  exit 0
fi
[ "${CONFIRM_BROADCAST:-}" = "YES_EX183_BSC" ] || { echo "ABORT: broadcast requires CONFIRM_BROADCAST=YES_EX183_BSC"; exit 1; }
[ -n "${PRIVATE_KEY:-}" ] || { echo "ABORT: export PRIVATE_KEY (never put it in a file)"; exit 1; }
SENDER="$(cast wallet address --private-key "$PRIVATE_KEY")"
SENDER_BNB="$(cast balance "$SENDER" --rpc-url "$RPC_URL")"
gt "$SENDER_BNB" 0 || { echo "ABORT: sender $SENDER has zero BNB for gas"; exit 1; }
run_script_sig() {
  local sig="$1"
  forge script script/ApplePieExecute.s.sol:ApplePieExecute --rpc-url "$RPC_URL" --sig "$sig" --broadcast --slow -vv
}
case "$ACTION" in
  deposit)
    out="$(run_script_sig "runDeposit()")"; printf '%s\n' "$out"
    REF="$(printf '%s\n' "$out" | sed -n 's/.*REF_VAULT[[:space:]]*\(0x[0-9a-fA-F]\{40\}\).*/\1/p' | tail -1)"
    VAULT="$(printf '%s\n' "$out" | sed -n 's/.*ATTACK_VAULT[[:space:]]*\(0x[0-9a-fA-F]\{40\}\).*/\1/p' | tail -1)"
    [ -n "$VAULT" ] || { echo "WARN: could not parse ATTACK_VAULT; check output"; }
    if [ -n "$REF" ] && [ -n "$VAULT" ]; then printf 'REF_VAULT=%s\nATTACK_VAULT=%s\n' "$REF" "$VAULT" > "$STATE_FILE"; echo "saved vault addresses to $STATE_FILE"; fi
    ;;
  claim)
    [ -n "$ATTACK_VAULT" ] || { echo "ABORT: set ATTACK_VAULT or run deposit first"; exit 1; }
    export ATTACK_VAULT INCLUDE_NATIVE="${INCLUDE_NATIVE:-0}"
    run_script_sig "runClaim()"
    ;;
  exit)
    [ -n "$ATTACK_VAULT" ] || { echo "ABORT: set ATTACK_VAULT or run deposit first"; exit 1; }
    export ATTACK_VAULT
    run_script_sig "runExit()"
    ;;
  *) echo "ABORT: action must be deposit|claim|exit"; exit 2 ;;
esac
