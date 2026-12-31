#!/usr/bin/env bash
# EX-404 Ferrum legacy allowance-drain execution package.
# Default: read-only preview / dry-run. Nothing is signed or sent unless --broadcast
# AND CONFIRM_BROADCAST=YES AND PRIVATE_RPC_URL are all set.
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
  [ -n "${PRIVATE_RPC_URL:-}" ] || { echo "ABORT: PRIVATE_RPC_URL env missing (use Flashbots Protect / MEV Blocker)" >&2; exit 3; }
  RPC="$PRIVATE_RPC_URL"
  EXTRA=(--broadcast --slow)
else
  [ -n "${RPC_URL:-}" ] || { echo "ABORT: RPC_URL env missing" >&2; exit 3; }
  RPC="$RPC_URL"
  EXTRA=()
fi
if [ "$STAGE" != "preview" ] && [ -z "${PRIVATE_KEY:-}" ]; then
  echo "ABORT: STAGE=$STAGE simulation needs PRIVATE_KEY env for vm.startBroadcast (dry-run sends nothing)" >&2
  exit 3
fi
echo "EX-404 STAGE=$STAGE MODE=$MODE (no transaction sent in dry-run)"
forge script FerrumDrain.s.sol:FerrumDrainScript --rpc-url "$RPC" -vvv "${EXTRA[@]}"
