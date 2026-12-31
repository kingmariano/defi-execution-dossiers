#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
: "${RPC_URL:?set RPC_URL to an Arbitrum One RPC endpoint (env only)}"
: "${PRIVATE_KEY:?set PRIVATE_KEY in env only; never commit/paste a key}"
if [ "${CONFIRM_BROADCAST:-NO}" != "YES_I_UNDERSTAND_EX351_NO_GO" ]; then
  echo "REFUSING TO BROADCAST: this is a NO-GO reproduction (UXUY has no exit). Set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX351_NO_GO explicitly after reviewing dry-run output." >&2
  exit 2
fi
ACTUAL_CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
if [ "$ACTUAL_CHAIN_ID" != "42161" ]; then
  echo "ABORT: chain id $ACTUAL_CHAIN_ID != 42161 (Arbitrum One)" >&2
  exit 1
fi
# Arbitrum One has no public mempool; transactions are submitted directly to the sequencer via RPC.
forge script script/EX351SellShares.s.sol:EX351SellShares --rpc-url "$RPC_URL" --broadcast -vvvv
