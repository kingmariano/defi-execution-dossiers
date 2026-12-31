#!/usr/bin/env bash
set -euo pipefail
# Guarded runner for EX-47 (Flock Manager JIT reward capture, Robinhood Chain 4663).
# DRY-RUN BY DEFAULT. Never prints secrets. Requires PRIVATE_KEY and RPC_URL in env.
: "${PRIVATE_KEY:?Set PRIVATE_KEY (EOA key, never commit)}"
: "${RPC_URL:?Set RPC_URL (Robinhood Chain RPC)}"
: "${AMOUNT:?Set AMOUNT (LP wei; e.g. 21867315500040372224 for ~$500 UP/WETH at pin 143743370)}"
VAULT="${VAULT:-0x46a22e09662b952f952B4896281C6f1d28349c8D}"
export VAULT
CHAIN_ID=$(cast chain-id --rpc-url "$RPC_URL")
if [ "$CHAIN_ID" != "4663" ]; then echo "ABORT: RPC chain-id $CHAIN_ID != 4663" >&2; exit 1; fi
echo "Preflight: chain-id=$CHAIN_ID vault=$VAULT amount=$AMOUNT"
echo "Sender: $(cast wallet address --private-key "$PRIVATE_KEY")"
echo "Pending check via script simulation..."
forge script script/Reinvest.s.sol --rpc-url "$RPC_URL" -vvv
if [ "${CONFIRM_BROADCAST:-NO}" != "YES" ]; then
  echo "DRY-RUN complete (no tx broadcast). To broadcast, rerun with CONFIRM_BROADCAST=YES $0"
  exit 0
fi
echo "CONFIRM_BROADCAST=YES set; broadcasting 4 EOA transactions..."
forge script script/Reinvest.s.sol --rpc-url "$RPC_URL" --broadcast -vvv
