#!/usr/bin/env bash
# EX-182 Cronos Bet guarded runner. Default is dry-run on a local fork (no key, no broadcast).
# Real broadcast requires --broadcast AND CONFIRM_BROADCAST=YES_EX182_CRONOS and PRIVATE_KEY from env.
set -euo pipefail
gt() { python3 -c 'import sys; sys.exit(0 if int(sys.argv[1])>int(sys.argv[2]) else 1)' "$1" "$2"; }
cd "$(dirname "$0")"
MODE="${1:-dry-run}"
if [ "$MODE" = "--broadcast" ] || [ "$MODE" = "broadcast" ]; then MODE="broadcast"; shift || true; else shift || true; fi
BROADCAST=0
for a in "$@"; do
  case "$a" in
    --broadcast) BROADCAST=1 ;;
    --dry-run) BROADCAST=0 ;;
    --help|-h) echo "usage: RPC_URL=... ./run.sh [dry-run|broadcast] [--broadcast]"; exit 0 ;;
    *) echo "ABORT: unknown arg $a"; exit 2 ;;
  esac
done
if [ "$MODE" = "broadcast" ]; then BROADCAST=1; fi
RPC_URL="${RPC_URL:-https://evm.cronos.org}"
CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
[ "$CHAIN_ID" = "25" ] || { echo "ABORT: chain id $CHAIN_ID != 25"; exit 1; }
P1=0x1C5759dAc17e8ebac77a43dBBBF1D5BeF476B78b
GAME=0xFde47E023BfB76C2cdE4e732Cab4466743C86b5e
PAIR=0xbf62c67eA509E86F07c8c69d0286c0636c50270b
POOL_BAL="$(cast balance $P1 --rpc-url "$RPC_URL")"
gt "$POOL_BAL" 1000000000000000000 || { echo "ABORT: pool balance $POOL_BAL too low"; exit 1; }
PAUSED="$(cast call $P1 'paused()(bool)' --rpc-url "$RPC_URL" | awk '{print $1}')"
[ "$PAUSED" = "false" ] || { echo "ABORT: legacy pool paused=true"; exit 1; }
echo "Preflight OK chain=25 P1=$P1 poolWei=$POOL_BAL paused=$PAUSED pair=$PAIR"
if [ "$BROADCAST" != "1" ]; then
  RPC_URL="$RPC_URL" FORK_BLOCK="${FORK_BLOCK:-113835014}" forge test --match-path test/DryRun.t.sol -vv
  echo "DRY-RUN complete. No transaction was signed or broadcast."
  exit 0
fi
[ "${CONFIRM_BROADCAST:-}" = "YES_EX182_CRONOS" ] || { echo "ABORT: broadcast requires CONFIRM_BROADCAST=YES_EX182_CRONOS"; exit 1; }
[ -n "${PRIVATE_KEY:-}" ] || { echo "ABORT: export PRIVATE_KEY (never put it in a file)"; exit 1; }
SENDER="$(cast wallet address --private-key "$PRIVATE_KEY")"
SENDER_BNB="$(cast balance "$SENDER" --rpc-url "$RPC_URL")"
gt "$SENDER_BNB" 0 || { echo "ABORT: sender $SENDER has zero CRO for gas"; exit 1; }
echo "Broadcast preflight OK sender=$SENDER gasBalanceWei=$SENDER_BNB"
forge script script/CronosBetDrain.s.sol:CronosBetDrainScript --rpc-url "$RPC_URL" --broadcast --slow -vv
