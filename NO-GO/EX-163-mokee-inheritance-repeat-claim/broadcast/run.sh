#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

STAGE="${1:-stage1}"
MODE="dry-run"
if [[ "${2:-}" == "--broadcast" || "${1:-}" == "--broadcast" ]]; then MODE="broadcast"; fi
if [[ "${1:-}" == "--broadcast" ]]; then STAGE="${2:-stage1}"; fi

if [[ "$MODE" == "broadcast" ]]; then
  if [[ "${CONFIRM_BROADCAST:-}" != "YES" ]]; then
    echo "Refusing to broadcast: set CONFIRM_BROADCAST=YES explicitly." >&2
    exit 2
  fi
  : "${RPC_URL:?RPC_URL env var required}"
  if [[ ! "$RPC_URL" =~ ^https?:// ]]; then echo "RPC_URL must be an http(s) URL" >&2; exit 2; fi
else
  : "${RPC_URL:?RPC_URL env var required even for dry-run (use a fork/archive endpoint)}"
  if [[ -n "${PRIVATE_KEY:-}${HEIR_PRIVATE_KEY:-}" ]]; then echo "NOTE: signing env vars are set but dry-run will NOT broadcast."; fi
fi

case "$STAGE" in
  stage1) SCRIPT="script/Stage1RegisterDeposit.s.sol:Stage1RegisterDeposit" ;;
  trigger) SCRIPT="script/Trigger.s.sol:Trigger" ;;
  claim) SCRIPT="script/Claim.s.sol:Claim" ;;
  reset) SCRIPT="script/ResetAndTrigger.s.sol:ResetAndTrigger" ;;
  *) echo "usage: ./run.sh [stage1|trigger|claim|reset] [--dry-run|--broadcast]" >&2; exit 2 ;;
esac
if [[ "$MODE" == "broadcast" ]]; then
  if [[ "$STAGE" == "claim" ]]; then : "${HEIR_PRIVATE_KEY:?HEIR_PRIVATE_KEY env var required for claim broadcast}"; : "${OWNER_ADDRESS:?OWNER_ADDRESS env var required for claim}";
  else : "${PRIVATE_KEY:?PRIVATE_KEY env var required}"; fi
  if [[ "$STAGE" == "stage1" || "$STAGE" == "reset" ]]; then : "${HEIR_ADDRESS:?HEIR_ADDRESS env var required}"; fi
fi
FORK_ARGS=()
if [[ -n "${FORK_BLOCK:-}" ]]; then FORK_ARGS+=(--fork-block-number "$FORK_BLOCK"); fi

if [[ "$MODE" == "broadcast" ]]; then
  echo "BROADCASTING $STAGE via configured RPC_URL (private RPC/sequencer RPC strongly recommended)"
  forge script "$SCRIPT" --rpc-url "$RPC_URL" "${FORK_ARGS[@]}" --broadcast --slow -vvvv
else
  echo "DRY-RUN (simulation only, no signature/broadcast) $STAGE via configured RPC_URL"
  if [[ -n "${PRIVATE_KEY:-}${HEIR_PRIVATE_KEY:-}" ]]; then
    forge script "$SCRIPT" --rpc-url "$RPC_URL" "${FORK_ARGS[@]}" -vvvv
  else
    forge script "$SCRIPT" --rpc-url "$RPC_URL" "${FORK_ARGS[@]}" --skip-simulation -vvvv
  fi
fi
