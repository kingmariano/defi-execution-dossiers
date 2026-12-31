#!/usr/bin/env bash
# EX-03 fork verification command (read-only, no broadcast)
set -euo pipefail
cd "$(dirname "$0")/../broadcast"
: "${BLOCKPI_RPC_URL:?set BLOCKPI_RPC_URL or RPC_URL to an Ethereum archive RPC; never commit key-bearing URLs}"
export RPC_URL="${RPC_URL:-$BLOCKPI_RPC_URL}"
FOUNDRY_OUT=/tmp/ex03_axis_out FOUNDRY_CACHE_PATH=/tmp/ex03_axis_cache \
  forge test --fork-url "$RPC_URL" --fork-block-number 26682367 -vv
