#!/usr/bin/env bash
# EX-144 default = SAFE DRY-RUN (no signing, no broadcast).
set -euo pipefail
cd "$(dirname "$0")"

: "${RPC_URL:?set RPC_URL to an Ethereum mainnet archive RPC (env only)}"
ACTION="${ACTION:-simulate}"
PIN_BLOCK="${PIN_BLOCK:-26702457}"

if [ "${CONFIRM_BROADCAST:-NO}" = "YES" ]; then
  echo "CONFIRM_BROADCAST=YES -> delegating to guarded submit.sh"
  exec ./submit.sh
fi

FORK_ARGS=(--fork-url "$RPC_URL")
if [ "$PIN_BLOCK" != "latest" ]; then
  FORK_ARGS+=(--fork-block-number "$PIN_BLOCK")
fi

case "$ACTION" in
  simulate)
    echo "DRY-RUN: fork simulation (block=${PIN_BLOCK}; read-only)"
    forge test "${FORK_ARGS[@]}" --match-test test_cleave_s4_extract_20 -vvv
    ;;
  split)
    echo "DRY-RUN: forge script simulation (split/buy; no --broadcast)"
    forge script script/CleaveExec.s.sol:SplitBuy --rpc-url "$RPC_URL" -vvvv
    ;;
  settle)
    echo "DRY-RUN: forge script simulation (settle/redeem; no --broadcast)"
    forge script script/CleaveExec.s.sol:SettleRedeem --rpc-url "$RPC_URL" -vvvv
    ;;
  exit)
    echo "DRY-RUN: forge script simulation (USDS->USDC->WETH->ETH; no --broadcast)"
    forge script script/CleaveExec.s.sol:ExitSwap --rpc-url "$RPC_URL" -vvvv
    ;;
  *)
    echo "Unknown ACTION=$ACTION (use simulate|split|settle|exit)" >&2
    exit 2
    ;;
esac
