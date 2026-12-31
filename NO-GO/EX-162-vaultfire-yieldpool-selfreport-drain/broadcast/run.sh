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
  : "${PRIVATE_KEY:?PRIVATE_KEY env var required for broadcast}"
  [[ "$PRIVATE_KEY" != 0x* ]] || true
  : "${RPC_URL:?RPC_URL env var required}"
  if [[ ! "$RPC_URL" =~ ^https?:// ]]; then echo "RPC_URL must be an http(s) URL" >&2; exit 2; fi
else
  : "${RPC_URL:?RPC_URL env var required even for dry-run (use a fork/archive endpoint)}"
  if [[ -n "${PRIVATE_KEY:-}" ]]; then echo "NOTE: PRIVATE_KEY is set but dry-run will NOT broadcast."; fi
fi

case "$STAGE" in
  stage1) SCRIPT="script/Stage1CreateAndRequest.s.sol:Stage1CreateAndRequest" ;;
  stage2) SCRIPT="script/Stage2Distribute.s.sol:Stage2Distribute"; : "${BOND_ID:?BOND_ID env var required for stage2}" ;;
  *) echo "usage: ./run.sh [stage1|stage2] [--dry-run|--broadcast]" >&2; exit 2 ;;
esac

FORK_ARGS=()
if [[ -n "${FORK_BLOCK:-}" ]]; then FORK_ARGS+=(--fork-block-number "$FORK_BLOCK"); fi
if [[ "$MODE" == "broadcast" ]]; then
  echo "BROADCASTING $STAGE via configured RPC_URL (private RPC strongly recommended)"
  forge script "$SCRIPT" --rpc-url "$RPC_URL" "${FORK_ARGS[@]}" --broadcast --slow -vvvv
else
  echo "DRY-RUN (simulation only, no signature/broadcast) $STAGE via configured RPC_URL"
  if [[ -n "${PRIVATE_KEY:-}" ]]; then
    forge script "$SCRIPT" --rpc-url "$RPC_URL" "${FORK_ARGS[@]}" -vvvv
  else
    forge script "$SCRIPT" --rpc-url "$RPC_URL" "${FORK_ARGS[@]}" --skip-simulation -vvvv
  fi
fi
