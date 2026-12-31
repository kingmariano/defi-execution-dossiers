#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
MODE="${1:---dry-run}"
CHAIN="${2:-arbitrum}"
case "$CHAIN" in
  arbitrum) RPC="${ARBITRUM_RPC_URL:-https://arb1.arbitrum.io/rpc}"; PIN=537927916 ;;
  optimism) RPC="${OPTIMISM_RPC_URL:-https://mainnet.optimism.io}"; PIN=161500450 ;;
  polygon)  RPC="${POLYGON_RPC_URL:-https://polygon.drpc.org}";      PIN=99929461 ;;
  *) echo "usage: $0 [--dry-run|--broadcast] <arbitrum|optimism|polygon>"; exit 2 ;;
esac
if [ "$MODE" = "--dry-run" ]; then
  env -u PRIVATE_KEY forge script script/DustCapture.s.sol:DustCapture \
    --rpc-url "$RPC" --fork-block-number "$PIN" -vv
elif [ "$MODE" = "--broadcast" ]; then
  [ "${CONFIRM_BROADCAST:-}" = "YES" ] || { echo "REFUSING: set CONFIRM_BROADCAST=YES to broadcast"; exit 1; }
  : "${PRIVATE_KEY:?set PRIVATE_KEY in env (never in files)}"
  forge script script/DustCapture.s.sol:DustCapture --rpc-url "$RPC" --broadcast --slow -vv
else
  echo "usage: $0 [--dry-run|--broadcast] <arbitrum|optimism|polygon>"; exit 2
fi
