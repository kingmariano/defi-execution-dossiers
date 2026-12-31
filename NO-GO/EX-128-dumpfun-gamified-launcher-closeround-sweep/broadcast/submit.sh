#!/usr/bin/env bash
set -euo pipefail
# Explicit broadcast wrapper for EX-128. Requires env:
#   CONFIRM_BROADCAST=YES
#   SOLANA_PRIVATE_KEY (base58 64-byte secret or JSON integer array; never echoed)
#   SOLANA_RPC_URL (private/staked or Jito-connected RPC; no key-bearing URL in files)
# Optional: JITO_BUNDLE_URL for private bundle submission of the signed tx.
cd "$(dirname "$0")"
if [ "${CONFIRM_BROADCAST:-NO}" != "YES" ]; then
  echo "REFUSING: set CONFIRM_BROADCAST=YES only after reading README and live gate is open" >&2
  exit 2
fi
if [ -z "${SOLANA_PRIVATE_KEY:-}" ]; then
  echo "REFUSING: SOLANA_PRIVATE_KEY is required in env" >&2
  exit 2
fi
if [ -z "${SOLANA_RPC_URL:-}" ]; then
  echo "REFUSING: SOLANA_RPC_URL is required in env" >&2
  exit 2
fi
exec python3 crank.py --broadcast
