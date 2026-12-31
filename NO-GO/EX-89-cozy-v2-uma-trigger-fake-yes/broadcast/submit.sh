#!/usr/bin/env bash
set -euo pipefail
DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$DIR"
# Explicit confirmation required; reads PRIVATE_KEY and RPC_URL only from environment.
: "${CONFIRM_BROADCAST:?Set CONFIRM_BROADCAST=YES_I_UNDERSTAND_LIVE_OPTIMISM_TXS to broadcast}"
[ "$CONFIRM_BROADCAST" = "YES_I_UNDERSTAND_LIVE_OPTIMISM_TXS" ] || { echo "ABORT: bad CONFIRM_BROADCAST value"; exit 1; }
: "${RPC_URL:?Set RPC_URL (Optimism mainnet RPC, env only)}"
: "${PRIVATE_KEY:?Set PRIVATE_KEY in env (never in files)}"
# Preflight is inside the script and will abort while Sets are paused / no connector pending redemption.
forge script CozyExploit.s.sol:CozyExploit --rpc-url "$RPC_URL" --broadcast -vvvv
