#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
# Guarded submission wrapper: usage: ./submit.sh <arbitrum|optimism|polygon>
CHAIN="${1:-arbitrum}"
case "$CHAIN" in
  arbitrum) RPC="${ARBITRUM_RPC_URL:-https://arb1.arbitrum.io/rpc}" ;;
  optimism) RPC="${OPTIMISM_RPC_URL:-https://mainnet.optimism.io}" ;;
  polygon)  RPC="${POLYGON_RPC_URL:-https://polygon.drpc.org}" ;;
  *) echo "usage: $0 <arbitrum|optimism|polygon>"; exit 2 ;;
esac
[ "${CONFIRM_BROADCAST:-}" = "YES" ] || { echo "REFUSING: set CONFIRM_BROADCAST=YES to broadcast"; exit 1; }
if [ -n "${SIGNED_TX_FILE:-}" ]; then
  [ -f "$SIGNED_TX_FILE" ] || { echo "SIGNED_TX_FILE not found"; exit 1; }
  RAW="$(tr -d '\n\r ' < "$SIGNED_TX_FILE")"
  cast publish --rpc-url "$RPC" "$RAW"
else
  : "${PRIVATE_KEY:?set PRIVATE_KEY in env or provide SIGNED_TX_FILE}"
  exec ./run.sh --broadcast "$CHAIN"
fi
