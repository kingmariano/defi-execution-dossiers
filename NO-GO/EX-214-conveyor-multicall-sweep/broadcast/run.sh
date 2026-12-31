#!/usr/bin/env bash
# EX-214 Conveyor multicast sweep (Polygon 137 / Optimism 10) — NO-GO audit package.
# Default: preflight + dry-run simulation (NO broadcast).
# Broadcast requires BOTH --broadcast AND CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX214.
set -euo pipefail
cd "$(dirname "$0")"
MODE="dry-run"
if [ "${1:-}" = "--broadcast" ]; then MODE="broadcast"; elif [ -n "${1:-}" ]; then echo "usage: $0 [--broadcast]"; exit 2; fi

: "${RPC_URL:?set RPC_URL (Polygon chain 137 or Optimism chain 10 RPC; never key-bearing in files)}"
: "${PRIVATE_KEY:?set PRIVATE_KEY in env (never echo or store)}"

ROUTER=0xd5eC61bCa0Af24Ad06BE431585A0920142C98890
MC=0x2c11a5A75048d0d1E1598aeC4B67A11F1e851293
CHAIN_ID=$(cast chain-id --rpc-url "$RPC_URL")
case "$CHAIN_ID" in 137|10) ;; *) echo "ABORT: chain id $CHAIN_ID is not Polygon(137)/Optimism(10)"; exit 1;; esac
SENDER=$(cast wallet address --private-key "$PRIVATE_KEY")
BLOCK=$(cast block-number --rpc-url "$RPC_URL")
[ "$(cast code "$ROUTER" --rpc-url "$RPC_URL")" != "0x" ] || { echo "ABORT: router has no code"; exit 1; }
[ "$(cast code "$MC" --rpc-url "$RPC_URL")" != "0x" ] || { echo "ABORT: multicall has no code"; exit 1; }
GOT_MC=$(cast call "$ROUTER" "CONVEYOR_MULTICALL()(address)" --rpc-url "$RPC_URL" | awk '{print $1}')
[ "${GOT_MC,,}" = "${MC,,}" ] || { echo "ABORT: CONVEYOR_MULTICALL $GOT_MC != $MC"; exit 1; }

if [ "$CHAIN_ID" = "137" ]; then
  TOKENS=(0x2791Bca1f2de4661ED88A30C99A7a9449Aa84174 0x03b54A6e9a984069379fae1a4fC4dBAE93B3bCCD)
  SYMS=(USDC.e wstETH)
else
  TOKENS=(0xDA10009cBd5D07dd0CeCc66161FC93D7c9000da1 0x350a791Bfc2C21F9Ed5d10980Dad2e2638ffa7f6 0x8700dAec35aF8Ff88c16BdF0418774CB3D7599B4 0x7F5c764cBc14f9669B88837ca1490cCa17c31607 0x1F32b1c2345538c0c6f582fCB022739c4A194Ebb 0xdFA46478F9e5EA86d57387849598dbFB2e964b02)
  SYMS=(DAI LINK SNX USDC.e wstETH miMATIC)
fi
echo "PREFLIGHT chain=$CHAIN_ID block=$BLOCK sender=$SENDER router=$ROUTER multicall=$MC"
TOTAL_NONZERO=0
for i in "${!TOKENS[@]}"; do
  B=$(cast call "${TOKENS[$i]}" "balanceOf(address)(uint256)" "$MC" --rpc-url "$RPC_URL" | awk '{print $1}')
  echo "PREFLIGHT multicall_${SYMS[$i]}_raw=$B"
  if [ "$B" != "0" ]; then TOTAL_NONZERO=$((TOTAL_NONZERO+1)); fi
done
[ "$TOTAL_NONZERO" -gt 0 ] || { echo "ABORT: no nonzero token balances in multicall"; exit 1; }

echo "WARNING (NO-GO): dollar value is dust; all-in economics after exit swaps and bridge/repatriation are negative. Do not broadcast for profit."
if [ "$MODE" = "broadcast" ]; then
  [ "${CONFIRM_BROADCAST:-NO}" = "YES_I_UNDERSTAND_EX214" ] || { echo "ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX214"; exit 1; }
  echo "BROADCASTING via private/configured RPC (do not use public mempool on mainnet L2s without mitigation)."
  forge script script/Sweep.s.sol:Sweep --rpc-url "${PRIVATE_RPC_URL:-$RPC_URL}" --broadcast -vvv
else
  echo "DRY-RUN (simulation only, no broadcast)."
  forge script script/Sweep.s.sol:Sweep --rpc-url "$RPC_URL" -vv
fi
