#!/usr/bin/env bash
# EX-315 MetastrikeBoxV3Operator free-mint runner (BSC 56). Default = DRY-RUN simulation only.
set -euo pipefail
cd "$(dirname "$0")"
RPC_URL="${RPC_URL:-https://bsc-dataseed.bnbchain.org}"
MODE="dry"
if [ "${1:-}" = "--broadcast" ]; then MODE="broadcast"; fi
if [ "$MODE" = "dry" ]; then
  echo "[dry-run] forge simulation only; no transactions will be broadcast."
  forge script script/Exploit.s.sol --rpc-url "$RPC_URL" -vv
  rm -rf ./broadcast ./cache ./out
  exit 0
fi
[ "${CONFIRM_BROADCAST:-}" = "YES" ] || { echo "Refusing broadcast: set CONFIRM_BROADCAST=YES and PRIVATE_KEY"; exit 2; }
: "${PRIVATE_KEY:?PRIVATE_KEY required}"
: "${RPC_URL:?RPC_URL required}"
echo "BROADCASTING EX-315 free mint. This is NO-GO economically; confirm you accept zero exit liquidity."
forge script script/Exploit.s.sol --rpc-url "$RPC_URL" --private-key "$PRIVATE_KEY" --broadcast -vv
