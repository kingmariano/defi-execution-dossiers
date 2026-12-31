#!/usr/bin/env bash
# EX-65 private-mempool submission wrapper. DEFAULTS TO DRY-RUN.
# Private routes on BSC (chain id 56): bloXroute Protect https://bsc.rpc.blxrbdn.com (default),
# 48Club https://privacy.bsc-rpc.com or your personal https://{prefix}.rpc.48.club,
# PancakeSwap MEV Guard https://bscrpc.pancakeswap.finance. Never send to a public mempool.
set -euo pipefail
cd "$(dirname "$0")"

if [ "${1:-}" != "--send" ]; then
  echo "DRY-RUN default: running guarded dry-run (pass --send with CONFIRM_BROADCAST=YES to submit privately)"
  exec ./run.sh --dry-run
fi

: "${RPC_URL:?export RPC_URL=<BSC mainnet read RPC>}"
: "${PRIVATE_KEY:?export PRIVATE_KEY=<your funded BSC EOA private key>}"
[ "${CONFIRM_BROADCAST:-}" = "YES" ] || { echo "ABORT: set CONFIRM_BROADCAST=YES" >&2; exit 1; }
BCAST_RPC="${PRIVATE_RPC_URL:-https://bsc.rpc.blxrbdn.com}"
CHAIN_ID="$(cast chain-id --rpc-url "$BCAST_RPC")"
[ "$CHAIN_ID" = "56" ] || { echo "ABORT: broadcast RPC chain-id=$CHAIN_ID expected 56" >&2; exit 1; }
export PRIVATE_RPC_URL="$BCAST_RPC"
exec ./run.sh --broadcast
