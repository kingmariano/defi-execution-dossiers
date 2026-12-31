#!/usr/bin/env bash
# Guarded raw-tx submission helper for EX-237. This script NEVER signs.
# Publishes an already-signed raw tx supplied via SIGNED_TX on Ink (chain id 57073).
set -euo pipefail
cd "$(dirname "$0")"

if [[ "${1:-}" != "--confirm" ]]; then
  echo "submit.sh is disabled by default and never signs. Sign the tx from unsigned_tx.json"
  echo "with your own signer, then run:"
  echo "  CONFIRM_SUBMIT=YES_SUBMIT_EX237 RPC_URL=<ink-rpc> SIGNED_TX=<raw-hex> ./submit.sh --confirm"
  exit 0
fi
[[ "${CONFIRM_SUBMIT:-}" == "YES_SUBMIT_EX237" ]] || { echo "ABORT: set CONFIRM_SUBMIT=YES_SUBMIT_EX237" >&2; exit 1; }
[[ "${ACKNOWLEDGE_NO_GO:-}" == "YES_ACCEPT_SUB5_DUST" ]] || { echo "ABORT: NO-GO dust package; set ACKNOWLEDGE_NO_GO=YES_ACCEPT_SUB5_DUST" >&2; exit 1; }
[[ -n "${SIGNED_TX:-}" ]] || { echo "ABORT: SIGNED_TX env must contain the already-signed raw tx hex" >&2; exit 1; }
[[ -n "${RPC_URL:-}" ]] || { echo "ABORT: RPC_URL env required" >&2; exit 1; }
CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
[[ "$CHAIN_ID" == "57073" ]] || { echo "ABORT: wrong chain id $CHAIN_ID (expected 57073)" >&2; exit 1; }
cast rpc eth_sendRawTransaction "$SIGNED_TX" --rpc-url "$RPC_URL"
