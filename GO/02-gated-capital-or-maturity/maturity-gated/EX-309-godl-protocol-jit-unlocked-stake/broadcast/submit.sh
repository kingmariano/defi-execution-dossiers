#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if [ "${CONFIRM_BROADCAST:-}" != "YES" ]; then
  echo "Refusing to broadcast: set CONFIRM_BROADCAST=YES explicitly." >&2
  exit 3
fi
if [ -z "${SOLANA_KEYPAIR_PATH:-}" ] && [ -z "${SOLANA_PRIVATE_KEY:-}" ]; then
  echo "Refusing to broadcast: SOLANA_KEYPAIR_PATH or SOLANA_PRIVATE_KEY env is not set." >&2
  exit 4
fi
export SOLANA_RPC_URL="${SOLANA_RPC_URL:-https://api.mainnet-beta.solana.com}"
PHASE="${1:-deposit}"
# Optional priority route: set SOLANA_RPC_URL to a Jito/staked private endpoint or use sendBundle externally.
exec python3 godl_strategy.py --broadcast "$PHASE"
