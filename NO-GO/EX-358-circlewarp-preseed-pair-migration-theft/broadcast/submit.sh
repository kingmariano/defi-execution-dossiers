#!/usr/bin/env bash
# Guarded launcher for EX-358. Dry-run default; broadcast requires CONFIRM_BROADCAST=YES and PRIVATE_KEY in env.
set -euo pipefail
cd "$(dirname "$0")"
MODE="dry-run"
STAGE="preseed"
while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) MODE="dry-run"; shift;;
    --broadcast) MODE="broadcast"; shift;;
    --stage) STAGE="${2:?stage required}"; shift 2;;
    *) echo "unknown arg: $1" >&2; exit 2;;
  esac
done
: "${RPC_URL:?set RPC_URL (Arc mainnet RPC; e.g. https://rpc.mainnet.arc.io)}"
if [ "$MODE" = "broadcast" ]; then
  [ "${CONFIRM_BROADCAST:-}" = "YES" ] || { echo "ABORT: --broadcast requires CONFIRM_BROADCAST=YES" >&2; exit 3; }
  [ -n "${PRIVATE_KEY:-}" ] || { echo "ABORT: PRIVATE_KEY env var required for broadcast (never put keys in CLI/files)" >&2; exit 3; }
  echo "WARNING: EX-358 verdict is NO-GO; broadcast is disabled by policy until a live victim trigger is observed." >&2
  echo "ABORT: NO-GO package will not broadcast. Use dry-run to inspect unsigned plan." >&2
  exit 4
fi
python3 ./arc_execute.py --dry-run --stage "$STAGE" "$@"
