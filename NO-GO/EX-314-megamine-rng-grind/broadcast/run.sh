#!/usr/bin/env bash
# Megamine EX-314 broadcast package runner. Default = DRY-RUN simulation only.
set -euo pipefail
cd "$(dirname "$0")"
RPC_URL="${RPC_URL:-https://mainnet.megaeth.com/rpc}"
MODE="dry"
if [ "${1:-}" = "--broadcast" ]; then MODE="broadcast"; fi
if [ "$MODE" = "dry" ]; then
  echo "[dry-run] forge simulation only; no transactions broadcast."
  forge script script/Phase1Start.s.sol --rpc-url "$RPC_URL" --skip-simulation -vv
  rm -rf ./broadcast ./cache ./out
  exit 0
fi
[ "${CONFIRM_BROADCAST:-}" = "YES" ] || { echo "Refusing broadcast: set CONFIRM_BROADCAST=YES and PRIVATE_KEY"; exit 2; }
: "${PRIVATE_KEY:?PRIVATE_KEY required}"
: "${RPC_URL:?RPC_URL required}"
echo "BROADCASTING Phase1Start only. Confirm you are funded and accept risk."
forge script script/Phase1Start.s.sol --rpc-url "$RPC_URL" --private-key "$PRIVATE_KEY" --broadcast -vv
echo "Phase1 sent. After 60s round end use: SETTLE_ATTACKER=<addr> ROUND_ID=<id> ./grind.sh --broadcast"
