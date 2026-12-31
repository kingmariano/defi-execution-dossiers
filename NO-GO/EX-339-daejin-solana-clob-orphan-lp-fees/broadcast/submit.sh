#!/usr/bin/env bash
# Guarded broadcast launcher. Requires explicit CONFIRM_BROADCAST=YES.
# Key is read from SOLANA_PRIVATE_KEY env only; never printed.
set -euo pipefail
cd "$(dirname "$0")"
if [ "${CONFIRM_BROADCAST:-}" != "YES" ]; then
  echo "REFUSING: broadcast requires CONFIRM_BROADCAST=YES" >&2; exit 1
fi
if [ -z "${SOLANA_PRIVATE_KEY:-}" ]; then
  echo "REFUSING: SOLANA_PRIVATE_KEY env var is required" >&2; exit 1
fi
export SOLANA_RPC_URL="${SOLANA_RPC_URL:-https://api.mainnet-beta.solana.com}"
node preflight.js
node attempt_fee_capture.js
