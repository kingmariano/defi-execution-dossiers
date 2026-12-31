#!/usr/bin/env bash
# EX-07 raw-send submitter (guarded). Default dry-run; broadcast requires --broadcast and CONFIRM_BROADCAST=YES.
set -euo pipefail
cd "$(dirname "$0")"
MODE="dry-run"
if [ "${1:-}" = "--broadcast" ]; then MODE="broadcast"; fi
if [ "${1:-}" != "" ] && [ "${1:-}" != "--broadcast" ]; then echo "usage: $0 [--broadcast]"; exit 2; fi
: "${RPC_URL:?set RPC_URL (Optimism chain id 10)}"
: "${PRIVATE_KEY:?set PRIVATE_KEY in env}"
ACTION="${ACTION:-deposit}"
DEPOSIT_UNITS="${DEPOSIT_UNITS:-1}"
VAULT="0xA5d8b370578f9E9EEb9Cf7B7fad6cd5Ab7D99a64"
USDC="0x0b2C639c533813f4Aa9D7837CAf62653d097Ff85"
CHAIN_ID=$(cast chain-id --rpc-url "$RPC_URL")
[ "$CHAIN_ID" = "10" ] || { echo "ABORT: chain id $CHAIN_ID != 10"; exit 1; }
SENDER=$(cast wallet address --private-key "$PRIVATE_KEY")
if [ "$ACTION" = "deposit" ]; then
  SUPPLY=$(cast call "$VAULT" "totalSupply()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
  [ "$SUPPLY" = "0" ] || { echo "ABORT: supply=$SUPPLY"; exit 1; }
  echo "PREFLIGHT action=deposit sender=$SENDER units=$DEPOSIT_UNITS supply=0"
  if [ "$MODE" = "broadcast" ]; then
    [ "${CONFIRM_BROADCAST:-NO}" = "YES" ] || { echo "ABORT: set CONFIRM_BROADCAST=YES"; exit 1; }
    cast send "$USDC" "approve(address,uint256)" "$VAULT" "$DEPOSIT_UNITS" --rpc-url "$RPC_URL" --private-key "$PRIVATE_KEY"
    cast send "$VAULT" "deposit(address,uint256)" "$USDC" "$DEPOSIT_UNITS" --rpc-url "$RPC_URL" --private-key "$PRIVATE_KEY"
  else
    echo "DRY-RUN: would send approve($VAULT,$DEPOSIT_UNITS) then deposit(USDC,$DEPOSIT_UNITS)"
  fi
elif [ "$ACTION" = "withdraw" ]; then
  SHARES=$(cast call "$VAULT" "balanceOf(address)(uint256)" "$SENDER" --rpc-url "$RPC_URL" | awk '{print $1}')
  COOL=$(cast call "$VAULT" "getExitRemainingCooldown(address)(uint256)" "$SENDER" --rpc-url "$RPC_URL" | awk '{print $1}')
  [ "$SHARES" != "0" ] && [ "$COOL" = "0" ] || { echo "ABORT: shares=$SHARES cooldown=$COOL"; exit 1; }
  echo "PREFLIGHT action=withdraw sender=$SENDER shares=$SHARES cooldown=0"
  if [ "$MODE" = "broadcast" ]; then
    [ "${CONFIRM_BROADCAST:-NO}" = "YES" ] || { echo "ABORT: set CONFIRM_BROADCAST=YES"; exit 1; }
    cast send "$VAULT" "withdraw(uint256)" "$SHARES" --rpc-url "$RPC_URL" --private-key "$PRIVATE_KEY"
  else
    echo "DRY-RUN: would send withdraw($SHARES)"
  fi
else
  echo "ABORT: ACTION must be deposit or withdraw"; exit 1
fi
