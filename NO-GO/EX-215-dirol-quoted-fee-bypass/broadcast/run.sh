#!/usr/bin/env bash
# EX-215 Dirol quotedAmountOut fee-bypass reproduction (Monad 143) — NO-GO audit package.
# Default: preflight + dry-run simulation (NO broadcast).
# Broadcast requires BOTH --broadcast AND CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX215.
set -euo pipefail
cd "$(dirname "$0")"
MODE="dry-run"
if [ "${1:-}" = "--broadcast" ]; then MODE="broadcast"; elif [ -n "${1:-}" ]; then echo "usage: $0 [--broadcast]"; exit 2; fi

: "${RPC_URL:?set RPC_URL (Monad chain 143 RPC; never key-bearing in files)}"
: "${PRIVATE_KEY:?set PRIVATE_KEY in env (never echo or store)}"
AMOUNT_IN="${AMOUNT_IN:-1000000000000000000}"
QUOTED_AMOUNT_OUT="${QUOTED_AMOUNT_OUT:-0}"
MIN_AMOUNT_OUT="${MIN_AMOUNT_OUT:-0}"
WRAP_MON="${WRAP_MON:-true}"

CORE=0x646462f4d0168a94fe1884c8ae82148a3618a18d
IMPL=0x41c5f86c0318b857dec0c8d6b973a858f718a17d
FEE=0x14f6c3b887d12147b80a0172099db0e62d368653
IMPL_SLOT=0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc

CHAIN_ID=$(cast chain-id --rpc-url "$RPC_URL")
[ "$CHAIN_ID" = "143" ] || { echo "ABORT: chain id $CHAIN_ID != 143"; exit 1; }
SENDER=$(cast wallet address --private-key "$PRIVATE_KEY")
BLOCK=$(cast block-number --rpc-url "$RPC_URL")
[ "$(cast code "$CORE" --rpc-url "$RPC_URL")" != "0x" ] || { echo "ABORT: core has no code"; exit 1; }
SLOT=$(cast storage "$CORE" "$IMPL_SLOT" --rpc-url "$RPC_URL")
[ "${SLOT: -40}" = "${IMPL:2}" ] || [ "${SLOT: -40}" = "${IMPL:2,,}" ] || { echo "ABORT: EIP1967 impl ${SLOT} != $IMPL"; exit 1; }
OWNER=$(cast call "$CORE" "owner()(address)" --rpc-url "$RPC_URL" | awk '{print $1}')
FEE_R=$(cast call "$CORE" "feeReceiver()(address)" --rpc-url "$RPC_URL" | awk '{print $1}')
FEE_BPS=$(cast call "$CORE" "feeBps()(uint16)" --rpc-url "$RPC_URL" | awk '{print $1}')
SURPLUS=$(cast call "$CORE" "surplusShareBps()(uint16)" --rpc-url "$RPC_URL" | awk '{print $1}')
[ "${FEE_R,,}" = "${FEE,,}" ] || { echo "ABORT: feeReceiver $FEE_R != $FEE"; exit 1; }
[ "$FEE_BPS" = "0" ] || { echo "ABORT: feeBps $FEE_BPS != 0"; exit 1; }
[ "$SURPLUS" = "3200" ] || { echo "ABORT: surplusShareBps $SURPLUS != 3200"; exit 1; }
MON_BAL=$(cast balance "$SENDER" --rpc-url "$RPC_URL")
if [ "$WRAP_MON" = "true" ] && [ "$MON_BAL" -lt "$AMOUNT_IN" ]; then echo "ABORT: sender MON balance $MON_BAL < AMOUNT_IN $AMOUNT_IN"; exit 1; fi
GAS_PRICE=$(cast gas-price --rpc-url "$RPC_URL")
echo "PREFLIGHT chain=$CHAIN_ID block=$BLOCK sender=$SENDER owner=$OWNER feeReceiver=$FEE_R feeBps=$FEE_BPS surplusShareBps=$SURPLUS"
echo "PREFLIGHT amountInWMON=$AMOUNT_IN quotedAmountOut=$QUOTED_AMOUNT_OUT minAmountOut=$MIN_AMOUNT_OUT wrapMon=$WRAP_MON senderMonWei=$MON_BAL gasPrice=$GAS_PRICE"

echo "WARNING (NO-GO): quotedAmountOut=0 suppresses the 32% surplus fee, but this is avoided protocol fee on your own swap, not cash profit; actual net P&L is negative after gas/bridge. Do not broadcast for profit."
if [ "$MODE" = "broadcast" ]; then
  [ "${CONFIRM_BROADCAST:-NO}" = "YES_I_UNDERSTAND_EX215" ] || { echo "ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX215"; exit 1; }
  echo "BROADCASTING via private/configured RPC (Monad has no private mempool; use own/private RPC)."
  forge script script/FeeBypass.s.sol:FeeBypass --rpc-url "${PRIVATE_RPC_URL:-$RPC_URL}" --broadcast -vvv
else
  echo "DRY-RUN (simulation only, no broadcast)."
  forge script script/FeeBypass.s.sol:FeeBypass --rpc-url "$RPC_URL" -vv
fi
