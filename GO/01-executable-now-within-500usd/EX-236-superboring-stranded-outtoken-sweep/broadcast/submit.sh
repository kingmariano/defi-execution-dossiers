#!/usr/bin/env bash
# Guarded raw-tx submission helper for EX-236. This script NEVER signs.
# It publishes already-signed raw transaction(s) supplied via SIGNED_TX (one tx per invocation)
# after explicit env confirmation, on Base (chain id 8453) only.
set -euo pipefail
cd "$(dirname "$0")"

if [[ "${1:-}" != "--confirm" ]]; then
  echo "submit.sh is disabled by default. It never signs. Have your own signer sign the"
  echo "deployment tx and sweep tx from unsigned_tx.json (or use run.sh --broadcast), then:"
  echo "  CONFIRM_SUBMIT=YES_SUBMIT_EX236 RPC_URL=<base-rpc> SIGNED_TX=<raw-hex> ./submit.sh --confirm"
  exit 0
fi
[[ "${CONFIRM_SUBMIT:-}" == "YES_SUBMIT_EX236" ]] || { echo "ABORT: set CONFIRM_SUBMIT=YES_SUBMIT_EX236" >&2; exit 1; }
[[ -n "${SIGNED_TX:-}" ]] || { echo "ABORT: SIGNED_TX env must contain the already-signed raw tx hex" >&2; exit 1; }
[[ -n "${RPC_URL:-}" ]] || { echo "ABORT: RPC_URL env required" >&2; exit 1; }
CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
[[ "$CHAIN_ID" == "8453" ]] || { echo "ABORT: wrong chain id $CHAIN_ID (expected 8453)" >&2; exit 1; }
cast rpc eth_sendRawTransaction "$SIGNED_TX" --rpc-url "$RPC_URL"
