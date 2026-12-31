#!/usr/bin/env bash
# Guarded raw-tx submission helper for EX-210. This script NEVER signs.
# It only publishes an already-signed raw transaction supplied via SIGNED_TX env after explicit confirmation.
set -euo pipefail
cd "$(dirname "$0")"
if [[ "${1:-}" != "--confirm" ]]; then
  echo "submit.sh disabled by default. This helper never signs; have your own signer produce SIGNED_TX, then run:"
  echo "  CONFIRM_SUBMIT=YES_SUBMIT_EX-210 RPC_URL=<base-rpc> SIGNED_TX=<raw-hex> ./submit.sh --confirm"
  exit 0
fi
[[ "${CONFIRM_SUBMIT:-}" == "YES_SUBMIT_EX-210" ]] || { echo "ABORT: set CONFIRM_SUBMIT=YES_SUBMIT_EX-210" >&2; exit 1; }
[[ -n "${SIGNED_TX:-}" ]] || { echo "ABORT: SIGNED_TX env must contain the already-signed raw tx hex" >&2; exit 1; }
[[ -n "${RPC_URL:-}" ]] || { echo "ABORT: RPC_URL env required" >&2; exit 1; }
CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
[[ "$CHAIN_ID" == "8453" ]] || { echo "ABORT: wrong chain id $CHAIN_ID" >&2; exit 1; }
cast rpc eth_sendRawTransaction "$SIGNED_TX" --rpc-url "$RPC_URL"
