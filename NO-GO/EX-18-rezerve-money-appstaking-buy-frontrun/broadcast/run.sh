#!/usr/bin/env bash
# EX-18 Rezerve Money (Ethereum mainnet chain 1) guarded broadcast wrapper.
# NO-GO: there is no live victim buyPosition orderflow. This wrapper refuses
# broadcast unless a victim is explicitly confirmed and CONFIRM_BROADCAST=YES.
set -euo pipefail
cd "$(dirname "$0")"

RPC_URL="${RPC_URL:-https://ethereum-rpc.publicnode.com}"
CHAIN_ID=1
MODE="${MODE:-preflight}"
CONFIRM_BROADCAST="${CONFIRM_BROADCAST:-NO}"
VICTIM_CONFIRMED="${VICTIM_CONFIRMED:-NO}"
SENDER_ADDRESS="${SENDER_ADDRESS:-}"
export RPC_URL MODE SENDER_ADDRESS

abort() { echo "ABORT: $*" >&2; exit 1; }

echo "[1/5] chain-id check"
ACTUAL_CHAIN=$(cast chain-id --rpc-url "$RPC_URL")
[ "$ACTUAL_CHAIN" = "$CHAIN_ID" ] || abort "chain id $ACTUAL_CHAIN != $CHAIN_ID"

echo "[2/5] live preflight reads"
STAKING=0xcD43c9c6ECCA33a0C3EF6E509f7559c5C5e46399
AUTHORITY=0x43A38A7Ba3417D675b7a78BF026A9cf6fA45417D
PAUSED=$(cast call "$AUTHORITY" "underEmergencyPause()(bool)" --rpc-url "$RPC_URL" | awk '{print $1}')
TOTAL=$(cast call "$STAKING" "totalStaked()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
LASTID=$(cast call "$STAKING" "lastId()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
echo "emergencyPause=$PAUSED totalStaked=$TOTAL lastId=$LASTID"
[ "$PAUSED" = "false" ] || abort "protocol emergency paused"

echo "[3/5] block/state check"
CURRENT_BLOCK=$(cast block-number --rpc-url "$RPC_URL")
echo "current_block=$CURRENT_BLOCK"

# Do not expand PRIVATE_KEY into process arguments (no keys in commands).
# If PRIVATE_KEY is set without SENDER_ADDRESS, the forge script derives the
# sender from PRIVATE_KEY in-memory via vm.addr and checks ownership/balance.
echo "[4/5] mode=$MODE sender=${SENDER_ADDRESS:-<derived by script if PRIVATE_KEY set>}"
if [ "$MODE" = "arm" ]; then
  AMOUNT_RZR="${AMOUNT_RZR:-1000000000000000000000}"
  DECLARED_VALUE_WEI="${DECLARED_VALUE_WEI:-1300000000000000000000}"
  SPLIT_RATIO_WEI="${SPLIT_RATIO_WEI:-990000000000000000}"
  export AMOUNT_RZR DECLARED_VALUE_WEI SPLIT_RATIO_WEI
elif [ "$MODE" = "inflate" ]; then
  [ -n "${TOKEN_ID:-}" ] || abort "TOKEN_ID env required for MODE=inflate"
  export TOKEN_ID
  TARGET_DECLARED_VALUE_WEI="${TARGET_DECLARED_VALUE_WEI:-1300000000000000000000}"
  export TARGET_DECLARED_VALUE_WEI
fi

MODE_ARG="dry-run"
if [ "${1:-}" = "--broadcast" ]; then MODE_ARG="broadcast"; fi

if [ "$MODE_ARG" = "broadcast" ]; then
  echo "[5/5] BROADCAST requested"
  [ "$CONFIRM_BROADCAST" = "YES" ] || abort "set CONFIRM_BROADCAST=YES to broadcast"
  [ "$VICTIM_CONFIRMED" = "YES" ] || abort "NO-GO: set VICTIM_CONFIRMED=YES only after verifying a live pending third-party buyPosition(TOKEN_ID) for an owned token"
  [ -n "${PRIVATE_KEY:-}" ] || abort "PRIVATE_KEY required to broadcast"
  [ "$MODE" != "preflight" ] || abort "MODE=preflight does not broadcast"
  forge script script/RezerveFrontRun.s.sol:RezerveFrontRunScript --rpc-url "$RPC_URL" --broadcast -vvvv
else
  echo "[5/5] DRY-RUN simulation only (no --broadcast)"
  if [ "$MODE" = "preflight" ] || [ -z "$SENDER_ADDRESS" ] && [ -z "${PRIVATE_KEY:-}" ]; then
    forge script script/RezerveFrontRun.s.sol:RezerveFrontRunScript --rpc-url "$RPC_URL" -vvvv
  elif [ -n "${PRIVATE_KEY:-}" ]; then
    forge script script/RezerveFrontRun.s.sol:RezerveFrontRunScript --rpc-url "$RPC_URL" -vvvv
  else
    forge script script/RezerveFrontRun.s.sol:RezerveFrontRunScript --rpc-url "$RPC_URL" --sender "$SENDER_ADDRESS" -vvvv
  fi
fi
