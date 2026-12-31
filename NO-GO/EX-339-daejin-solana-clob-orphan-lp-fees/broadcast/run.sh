#!/usr/bin/env bash
# DRY-RUN / PREFLIGHT ONLY. Never broadcasts.
set -euo pipefail
cd "$(dirname "$0")"
export SOLANA_RPC_URL="${SOLANA_RPC_URL:-https://api.mainnet-beta.solana.com}"
echo "[run.sh] Read-only preflight against $SOLANA_RPC_URL (no key, no signing, no broadcast)"
node preflight.js
echo "[run.sh] If preflight had passed, attempt_fee_capture.js stays dry-run unless CONFIRM_BROADCAST=YES."
