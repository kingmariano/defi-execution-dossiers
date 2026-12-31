#!/usr/bin/env bash
# EX-286 NEKO legacy GFF staking auth-bypass - GUARDED broadcast.
# Requires explicit env confirmation and key from env only. Never prints key.
set -euo pipefail
cd "$(dirname "$0")"

if [[ "${CONFIRM_BROADCAST:-}" != "YES_EX286" ]]; then
  echo "Refusing to broadcast: set CONFIRM_BROADCAST=YES_EX286" >&2
  exit 2
fi
if [[ -z "${PRIVATE_KEY:-}" ]]; then
  echo "Refusing to broadcast: PRIVATE_KEY env var missing (ed25519:...)" >&2
  exit 2
fi
if [[ -z "${NEAR_ACCOUNT_ID:-}" ]]; then
  echo "Refusing to broadcast: NEAR_ACCOUNT_ID env var missing" >&2
  exit 2
fi
: "${NEAR_RPC_URL:=https://rpc.mainnet.fastnear.com}"
export NEAR_RPC_URL
: "${STAKE_TOKEN_IDS:=1203}"
: "${OLDFT_TOKEN_IDS:=220}"

echo "Preflight before broadcast (aborts on code-hash/custody mismatch)..."
node near_exploit.js --dry-run >/tmp/ex286_preflight.json
node near_exploit.js --broadcast
