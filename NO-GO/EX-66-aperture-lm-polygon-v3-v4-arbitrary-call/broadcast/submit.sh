#!/usr/bin/env bash
# EX-66 private-mempool submission wrapper. DEFAULTS TO DRY-RUN.
# Polygon PoS private routes: Polygon Private Mempool endpoint (obtain from Polygon dashboard;
# free tier) or bloXroute Polygon private submission (polygon_private_tx via cloud API, auth header).
# Set PRIVATE_RPC_URL to the RPC form of a private endpoint; never submit to a public mempool.
set -euo pipefail
cd "$(dirname "$0")"

if [ "${1:-}" != "--send" ]; then
  echo "DRY-RUN default: running guarded dry-run (pass --send with CONFIRM_BROADCAST=YES to submit privately)"
  exec ./run.sh --dry-run
fi

: "${RPC_URL:?export RPC_URL=<Polygon mainnet read RPC>}"
: "${PRIVATE_KEY:?export PRIVATE_KEY=<your funded Polygon EOA private key>}"
: "${PRIVATE_RPC_URL:?export PRIVATE_RPC_URL=<Polygon Private Mempool endpoint or private tx RPC>}"
[ "${CONFIRM_BROADCAST:-}" = "YES" ] || { echo "ABORT: set CONFIRM_BROADCAST=YES" >&2; exit 1; }
CHAIN_ID="$(cast chain-id --rpc-url "$PRIVATE_RPC_URL")"
[ "$CHAIN_ID" = "137" ] || { echo "ABORT: broadcast RPC chain-id=$CHAIN_ID expected 137" >&2; exit 1; }
exec ./run.sh --broadcast
