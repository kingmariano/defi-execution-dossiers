#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if [ "${1:-}" != "--broadcast" ]; then
  echo "Refusing: usage ./submit.sh --broadcast" >&2
  exit 2
fi
if [ "${CONFIRM_BROADCAST:-}" != "YES" ]; then
  echo "Refusing to broadcast: set CONFIRM_BROADCAST=YES only after reading REPORT.md and confirming NO-GO conditions have flipped" >&2
  exit 1
fi
: "${PRIVATE_KEY:?set PRIVATE_KEY in env only}"
: "${PRIVATE_RPC_URL:?set PRIVATE_RPC_URL (direct Robinhood Chain sequencer/RPC; no private mempool verified)}"
export STAGE="${STAGE:-preview}"
export DEPOSIT_USDG="${DEPOSIT_USDG:-490000000}"
echo "[broadcast] CONFIRM_BROADCAST=YES acknowledged; broadcasting STAGE=${STAGE}"
forge script AstroConditional.s.sol:AstroConditional --rpc-url "$PRIVATE_RPC_URL" --broadcast -vvvv
