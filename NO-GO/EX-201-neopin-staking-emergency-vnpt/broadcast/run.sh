#!/usr/bin/env bash
# EX-201 NEOPIN Staking - guarded launcher (Kaia, chain id 8217)
# Default = DRY-RUN simulation. No broadcast without --broadcast + CONFIRM_BROADCAST=YES.
# NO-GO: vNPT has no observable exit; this package is for audit/reproduction only.
set -euo pipefail
cd "$(dirname "$0")"

STAGE="enter"
MODE="dry-run"
while [[ $# -gt 0 ]]; do
  case "$1" in
    --broadcast) MODE="broadcast"; shift ;;
    --dry-run) MODE="dry-run"; shift ;;
    --stage) STAGE="${2:-}"; shift 2 ;;
    *) echo "ABORT: unknown arg $1" >&2; exit 2 ;;
  esac
done
[[ "$STAGE" == "enter" || "$STAGE" == "exit" ]] || { echo "ABORT: --stage must be enter or exit" >&2; exit 2; }
[[ -n "${RPC_URL:-}" ]] || { echo "ABORT: RPC_URL env var required (Kaia archive/read RPC; not stored in files)" >&2; exit 2; }
CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
[[ "$CHAIN_ID" == "8217" ]] || { echo "ABORT: RPC_URL chain id $CHAIN_ID != 8217 (Kaia)" >&2; exit 2; }
OWNER="$(cast call 0x306ee01a6bA3b4a8e993fA2C1ADC7ea24462000c 'owner()(address)' --rpc-url "$RPC_URL")"
POOLS="$(cast call 0x306ee01a6bA3b4a8e993fA2C1ADC7ea24462000c 'poolLength()(uint256)' --rpc-url "$RPC_URL" | awk '{print $1}')"
NPTBAL="$(cast call 0xE06597D02A2C3AA7a9708DE2Cfa587B128bd3815 'balanceOf(address)(uint256)' 0x306ee01a6bA3b4a8e993fA2C1ADC7ea24462000c --rpc-url "$RPC_URL" | awk '{print $1}')"
VNPTSUP="$(cast call 0xA3935a0A6546719502AA28BC32C623AB69bbE7b6 'totalSupply()(uint256)' --rpc-url "$RPC_URL" | awk '{print $1}')"
[[ "$POOLS" == "2" ]] || { echo "ABORT: poolLength=$POOLS expected 2" >&2; exit 2; }
[[ "$OWNER" != "0x0000000000000000000000000000000000000000" ]] || { echo "ABORT: owner zero" >&2; exit 2; }
echo "Preflight OK: chain=8217 stage=$STAGE owner=$OWNER pools=$POOLS stakingNPT=$NPTBAL vNPTsupply=$VNPTSUP"

if [[ "$MODE" == "broadcast" ]]; then
  [[ "${CONFIRM_BROADCAST:-}" == "YES" ]] || { echo "ABORT: broadcast requires CONFIRM_BROADCAST=YES" >&2; exit 2; }
  [[ -n "${PRIVATE_KEY:-}" ]] || { echo "ABORT: broadcast requires PRIVATE_KEY env var (never stored in files)" >&2; exit 2; }
  SENDER="$(cast wallet address --private-key "$PRIVATE_KEY")"
  BAL="$(cast balance "$SENDER" --rpc-url "$RPC_URL")"
  echo "LIVE BROADCAST MODE: chain=8217 sender=$SENDER balanceWei=$BAL stage=$STAGE (no keys printed)"
  if [[ "$STAGE" == "enter" ]] && (( BAL < 1000000000000000000 )); then echo "ABORT: sender needs >=0.001 KAIA for gas/NPT purchase" >&2; exit 2; fi
  if [[ "$STAGE" == "exit" ]]; then
    UNLOCK="$(cast call 0x306ee01a6bA3b4a8e993fA2C1ADC7ea24462000c 'userInfo(uint256,address)(uint256,uint256,uint256,uint256)' 0 "$SENDER" --rpc-url "$RPC_URL" | tail -1 | awk '{print $1}')"
    BN="$(cast block-number --rpc-url "$RPC_URL")"
    (( BN > UNLOCK )) || { echo "ABORT: still locked: block=$BN unlock=$UNLOCK" >&2; exit 2; }
  fi
  STAGE="$STAGE" EXECUTION_DRY_RUN=false forge script script/EX201Stake.s.sol:EX201Stake --rpc-url "$RPC_URL" --broadcast -vvvv
else
  SENDER="${SENDER_ADDRESS:-0x000000000000000000000000000000000000bEEF}"
  echo "DRY-RUN MODE: simulating stage=$STAGE from $SENDER with cheat-funded local balance; no broadcast."
  STAGE="$STAGE" SENDER_ADDRESS="$SENDER" EXECUTION_DRY_RUN=true forge script script/EX201Stake.s.sol:EX201Stake --rpc-url "$RPC_URL" --sender "$SENDER" --skip-simulation -vvvv
fi
