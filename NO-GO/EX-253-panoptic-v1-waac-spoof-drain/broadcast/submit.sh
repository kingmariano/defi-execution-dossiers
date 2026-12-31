#!/usr/bin/env bash
# EX-253 private-mempool submission wrapper (NO-GO guarded).
# Uses Flashbots Protect by default; no key material in this file.
set -euo pipefail
cd "$(dirname "$0")"
export PRIVATE_RPC_URL="${PRIVATE_RPC_URL:-REDACTED}"
export CONFIRM_BROADCAST="${CONFIRM_BROADCAST:-NO}"
echo "EX-253 NO-GO: submit.sh delegates to run.sh --broadcast using PRIVATE_RPC_URL=$PRIVATE_RPC_URL"
echo "Required env: PRIVATE_KEY, RPC_URL, CONFIRM_BROADCAST=YES, CONFIRM_NO_GO_OVERRIDE=YES"
exec ./run.sh --broadcast
