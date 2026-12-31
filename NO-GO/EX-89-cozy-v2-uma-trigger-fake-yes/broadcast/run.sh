#!/usr/bin/env bash
set -euo pipefail
DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$DIR"
: "${RPC_URL:?Set RPC_URL to an Optimism mainnet RPC endpoint (env only; never commit key-bearing URLs)}"
# Default: simulation only (no --broadcast flag, no signing, no funds move).
forge script CozyExploit.s.sol:CozyExploit --rpc-url "$RPC_URL" -vvvv
