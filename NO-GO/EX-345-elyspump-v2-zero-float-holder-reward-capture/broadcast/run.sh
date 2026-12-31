#!/usr/bin/env bash
set -euo pipefail
# Guarded runner for EX-345 (ElysPump V2 zero-float holder reward capture, Elysium 99901).
# DRY-RUN BY DEFAULT. Never prints secrets. Requires PRIVATE_KEY (for Foundry sender/signing),
# RPC_URL and RECIPIENT. Only broadcasts with CONFIRM_BROADCAST=YES.
: "${PRIVATE_KEY:?Set PRIVATE_KEY (EOA key, never commit or echo)}"
: "${RPC_URL:?Set RPC_URL (Elysium RPC, e.g. https://rpc.elysium.kinetiq.xyz)}"
: "${RECIPIENT:?Set RECIPIENT (address receiving HYPE proceeds)}"
export RECIPIENT
CHAIN_ID=$(cast chain-id --rpc-url "$RPC_URL")
if [ "$CHAIN_ID" != "99901" ]; then echo "ABORT: RPC chain-id $CHAIN_ID != 99901" >&2; exit 1; fi
echo "Preflight: chain-id=$CHAIN_ID recipient=$RECIPIENT"
echo "Sender: $(cast wallet address --private-key "$PRIVATE_KEY")"
forge script script/Attack.s.sol --rpc-url "$RPC_URL" -vvv
if [ "${CONFIRM_BROADCAST:-NO}" != "YES" ]; then
  echo "DRY-RUN complete (no tx broadcast). To broadcast, rerun with CONFIRM_BROADCAST=YES $0"
  exit 0
fi
echo "CONFIRM_BROADCAST=YES set; broadcasting atomic deploy+claim transaction..."
forge script script/Attack.s.sol --rpc-url "$RPC_URL" --broadcast -vvv
