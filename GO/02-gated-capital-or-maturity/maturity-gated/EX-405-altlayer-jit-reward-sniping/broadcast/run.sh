#!/usr/bin/env bash
# EX-405 AltLayer reALT JIT/stream package. Default: read-only preview/dry-run.
# Broadcast only with --broadcast AND CONFIRM_BROADCAST=YES AND PRIVATE_RPC_URL.
set -euo pipefail
cd "$(dirname "$0")"
export STAGE="${STAGE:-preview}"
MODE="dry-run"
for arg in "$@"; do
  case "$arg" in
    --dry-run) MODE="dry-run" ;;
    --broadcast) MODE="broadcast" ;;
    *) echo "unknown arg: $arg" >&2; exit 2 ;;
  esac
done
if [ "$MODE" = "broadcast" ]; then
  [ "${CONFIRM_BROADCAST:-}" = "YES" ] || { echo "ABORT: --broadcast requires CONFIRM_BROADCAST=YES" >&2; exit 3; }
  [ -n "${PRIVATE_KEY:-}" ] || { echo "ABORT: PRIVATE_KEY env missing" >&2; exit 3; }
  [ -n "${PRIVATE_RPC_URL:-}" ] || { echo "ABORT: PRIVATE_RPC_URL env missing (Flashbots Protect / MEV Blocker)" >&2; exit 3; }
  RPC="$PRIVATE_RPC_URL"
  EXTRA=(--broadcast --slow)
else
  [ -n "${RPC_URL:-}" ] || { echo "ABORT: RPC_URL env missing" >&2; exit 3; }
  RPC="$RPC_URL"
  EXTRA=()
fi
if [ "$STAGE" != "preview" ] && [ -z "${PRIVATE_KEY:-}" ]; then
  echo "ABORT: STAGE=$STAGE simulation requires PRIVATE_KEY env for vm.startBroadcast (dry-run sends nothing)" >&2
  exit 3
fi
echo "EX-405 STAGE=$STAGE MODE=$MODE (no transaction sent in dry-run)"
forge script AltLayerJit.s.sol:AltLayerJitScript --rpc-url "$RPC" -vvv "${EXTRA[@]}"
