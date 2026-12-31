#!/usr/bin/env bash
# EX-04 Mezo fork verification (read-only, no broadcast)
set -euo pipefail
cd "$(dirname "$0")/../broadcast"
: "${MEZO_RPC_URL:?set MEZO_RPC_URL to Mezo mainnet RPC (env only)}"
: "${PRIVATE_KEY:?set PRIVATE_KEY in env for the local test signer (never broadcast)}"
FOUNDRY_OUT=/tmp/ex04_mezo_out FOUNDRY_CACHE_PATH=/tmp/ex04_mezo_cache \
  forge test --fork-url "$MEZO_RPC_URL" --fork-block-number 14056563 -vv
