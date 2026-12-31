#!/usr/bin/env bash
# EX-173 PizzaX native BNB miner accrual + self-referral drain (BSC chainId 56).
# VERDICT: NO-GO — maximum net after gas/bridge < $5; requires daily sell txs for >=1 day.
# Default: read-only fork dry-run (no broadcast, no key).
# Broadcast requires explicit gates, PRIVATE_KEY from env, and private BSC RPC.
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"
PIN_BLOCK="${PIN_BLOCK:-141276375}"
case "${1:-}" in
  ""|--dry-run) MODE="dry-run" ;;
  --broadcast-start) MODE="broadcast-start" ;;
  --broadcast-sell) MODE="broadcast-sell" ;;
  *) echo "usage: $0 [--dry-run|--broadcast-start|--broadcast-sell]" >&2; exit 2 ;;
esac

if [ "$MODE" = "dry-run" ]; then
  FORK_RPC_URL="${FORK_RPC_URL:-${RPC_URL:-https://bsc-rpc.publicnode.com}}"
  CHAIN_ID="$(cast chain-id --rpc-url "$FORK_RPC_URL" 2>/dev/null || true)"
  [ "$CHAIN_ID" = "56" ] || { echo "ABORT: fork RPC chain id '$CHAIN_ID' != 56" >&2; exit 1; }
  echo "=== EX-173 DRY RUN (simulation only, no tx signed/broadcast) pin=$PIN_BLOCK ==="
  DRY_RUN=true forge script script/EX173.s.sol:EX173Script \
    --fork-url "$FORK_RPC_URL" --fork-block-number "$PIN_BLOCK" -vv
  echo "=== EX-173 DRY RUN COMPLETE: no transaction signed or broadcast ==="
else
  : "${RPC_URL:?ABORT: export RPC_URL (BSC private RPC, e.g. https://bsc.rpc.blxrbdn.com)}"
  [ "${CONFIRM_BROADCAST:-}" = "YES_BROADCAST_EX-173" ] || { echo "ABORT: set CONFIRM_BROADCAST=YES_BROADCAST_EX-173" >&2; exit 1; }
  [ "${EX173_ACK_NO_GO:-}" = "YES_I_UNDERSTAND_NO_GO" ] || { echo "ABORT: EX-173 is NO-GO (max net < $5). Set EX173_ACK_NO_GO=YES_I_UNDERSTAND_NO_GO to proceed anyway." >&2; exit 1; }
  : "${PRIVATE_KEY:?ABORT: export PRIVATE_KEY from env (never stored in files)}"
  CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
  [ "$CHAIN_ID" = "56" ] || { echo "ABORT: RPC chain id '$CHAIN_ID' != 56" >&2; exit 1; }
  if [ "$MODE" = "broadcast-start" ]; then
    STAGE="start"
  else
    STAGE="sell"
    : "${EX173_RUNNER:?ABORT: set EX173_RUNNER to the PizzaXRunner deployed by --broadcast-start}"
  fi
  echo "=== EX-173 BROADCAST stage=$STAGE (NO-GO acknowledged; use private RPC only) ==="
  DRY_RUN=false EX173_STAGE="$STAGE" forge script script/EX173.s.sol:EX173Script --rpc-url "$RPC_URL" --broadcast -vv
fi
