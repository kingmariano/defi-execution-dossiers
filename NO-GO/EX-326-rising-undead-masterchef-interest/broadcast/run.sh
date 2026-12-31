#!/usr/bin/env bash
# EX-326 Rising Undead Kava — guarded reproduction (NO-GO: exit ~$0.056)
# Default = DRY-RUN preflight (no signing/broadcast).
# Broadcast requires --broadcast AND CONFIRM_BROADCAST=YES_BROADCAST_EX326 AND PRIVATE_KEY in env.
set -euo pipefail
cd "$(dirname "$0")"
MODE="dry-run"
if [[ "${1:-}" == "--broadcast" ]]; then MODE="broadcast"; shift || true; fi
: "${RPC_URL:?ABORT: export RPC_URL for Kava EVM (chain id 2222)}"
CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
[[ "$CHAIN_ID" == "2222" ]] || { echo "ABORT: chain id $CHAIN_ID != 2222"; exit 2; }
CHEF=0xc732471083342a842a728221878327c8DeE8aEDB
USDT=0xB44a9B6905aF7c801311e8F4E76932ee959c663C
USDC=0xfA9343C3897324496A05fC75abeD6bAC29f8A40f
BAL_U="$(cast call "$USDT" 'balanceOf(address)(uint256)' "$CHEF" --rpc-url "$RPC_URL" | awk '{print $1}')"
BAL_C="$(cast call "$USDC" 'balanceOf(address)(uint256)' "$CHEF" --rpc-url "$RPC_URL" | awk '{print $1}')"
[[ "$BAL_U" != "0" && "$BAL_C" != "0" ]] || { echo "ABORT: contract balance is zero (already drained)"; exit 2; }
echo "Preflight OK: Kava chain 2222; chef USDT=$BAL_U units, USDC=$BAL_C units"
if [[ "$MODE" == "broadcast" ]]; then
  [[ "${CONFIRM_BROADCAST:-}" == "YES_BROADCAST_EX326" ]] || { echo "ABORT: requires CONFIRM_BROADCAST=YES_BROADCAST_EX326"; exit 2; }
  : "${PRIVATE_KEY:?ABORT: export PRIVATE_KEY for broadcast (never in files)}"
  echo "BROADCAST ENABLED (WARNING: NO-GO, exit ~$0.056). STAGE=${STAGE:-deploy}"
  if [[ -n "${FORK_BLOCK:-}" ]]; then
    forge script script/Execute.s.sol:Execute --rpc-url "$RPC_URL" --broadcast --slow -vvvv
  else
    forge script script/Execute.s.sol:Execute --rpc-url "$RPC_URL" --broadcast --slow -vvvv
  fi
else
  echo "DRY-RUN: preflight only at FORK_BLOCK=${FORK_BLOCK:-latest}; no signing/broadcast."
  if [[ -n "${FORK_BLOCK:-}" ]]; then
    STAGE=preflight forge script script/Execute.s.sol:Execute --rpc-url "$RPC_URL" --fork-block-number "$FORK_BLOCK" -vv
  else
    STAGE=preflight forge script script/Execute.s.sol:Execute --rpc-url "$RPC_URL" -vv
  fi
fi
