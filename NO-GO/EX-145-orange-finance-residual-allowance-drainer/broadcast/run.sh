#!/usr/bin/env bash
# EX-145 default = SAFE DRY-RUN (no signing, no broadcast).
set -euo pipefail
cd "$(dirname "$0")"

: "${RPC_URL:?set RPC_URL to an Arbitrum One RPC (env only)}"
ACTION="${ACTION:-simulate}"
PIN_BLOCK="${PIN_BLOCK:-latest}"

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
    forge test "${FORK_ARGS[@]}" \
      --match-test "test_allowanceDrainProfit|test_fullDrainKnown26|test_control" -vvv
    ;;
  draft)
    echo "DRY-RUN: forge script simulation (Multicall3 drain; no --broadcast)"
    forge script script/Drain.s.sol:Drain --rpc-url "$RPC_URL" -vvvv
    ;;
  *)
    echo "Unknown ACTION=$ACTION (use simulate|draft)" >&2
    exit 2
    ;;
esac
