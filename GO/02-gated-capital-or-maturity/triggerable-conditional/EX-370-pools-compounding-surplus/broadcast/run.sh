#!/usr/bin/env bash
# EX-370 Pools CompoundingClaimRecipient fee-stream claim (Robinhood Chain 4663).
# Default mode is DRY-RUN (forge script simulation, no --broadcast).
# Broadcast requires BOTH CONFIRM_BROADCAST=YES and BCAST=YES.
set -euo pipefail
cd "$(dirname "$0")"
MODE="${1:---dry-run}"
: "${RPC_URL:?set RPC_URL (Robinhood Chain JSON-RPC; do not commit key-bearing URLs)}"
: "${PRIVATE_KEY:?set PRIVATE_KEY in env (never written to files or logs)}"
WALLET="$(cast wallet address --private-key "$PRIVATE_KEY")"
if [ "${SKIP_PREFLIGHT:-NO}" != "YES" ]; then
  python3 ./check_profit.py --rpc-url "$RPC_URL" \
    --min-profit-usd "${MIN_PROFIT_USD:-5.5}" \
    --eth-usd "${ETH_USD:-1568.76617215}" \
    --bridge-buffer "${BRIDGE_BUFFER_USD:-0.85}"
fi
export CAPITAL_WEI="${CAPITAL_WEI:-30000000000000000}"          # 0.03 ETH working capital
export MIN_PROFIT_WEI="${MIN_PROFIT_WEI:-3500000000000000}"      # 0.0035 ETH (~$5.5) on-chain profit guard; set 0 to skip guard in mechanic dry-run
echo "Wallet: $WALLET | mode: $MODE | capitalWei: $CAPITAL_WEI | minProfitWei: $MIN_PROFIT_WEI"
if [ "$MODE" = "--broadcast" ]; then
  if [ "${CONFIRM_BROADCAST:-}" != "YES" ] || [ "${BCAST:-}" != "YES" ]; then
    echo "REFUSING BROADCAST: set CONFIRM_BROADCAST=YES and BCAST=YES only after dry-run review."; exit 2
  fi
  forge script script/PoolsClaim.s.sol:PoolsClaim --rpc-url "$RPC_URL" --broadcast --gas-limit 3000000 -vvvv
else
  forge script script/PoolsClaim.s.sol:PoolsClaim --rpc-url "$RPC_URL" --gas-limit 3000000 -vvvv
fi
