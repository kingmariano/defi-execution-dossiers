#!/usr/bin/env bash
# Guarded broadcast wrapper. Requires explicit confirmation and private mempool RPC.
set -euo pipefail
cd "$(dirname "$0")"
[ "${CONFIRM_BROADCAST:-}" = "YES" ] || { echo "ABORT: set CONFIRM_BROADCAST=YES to broadcast EX-404" >&2; exit 3; }
[ -n "${PRIVATE_KEY:-}" ] || { echo "ABORT: PRIVATE_KEY env missing" >&2; exit 3; }
[ -n "${PRIVATE_RPC_URL:-}" ] || { echo "ABORT: PRIVATE_RPC_URL env missing (Flashbots Protect REDACTED or MEV Blocker https://rpc.mevblocker.io)" >&2; exit 3; }
STAGE="${STAGE:-drain}" ./run.sh --broadcast
