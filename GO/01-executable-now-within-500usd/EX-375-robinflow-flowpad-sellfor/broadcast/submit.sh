#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
CONFIRM=YES_I_UNDERSTAND_EX375_RISK
if [[ "${CONFIRM_BROADCAST:-}" != "$CONFIRM" ]]; then
  echo "ABORT: set CONFIRM_BROADCAST=$CONFIRM to broadcast EX-375" >&2; exit 1
fi
if [[ -z "${PRIVATE_KEY:-}" ]]; then
  echo "ABORT: PRIVATE_KEY env is required (read from your own environment; never stored here)" >&2; exit 2
fi
if [[ -z "${RPC_URL:-}" ]]; then
  echo "ABORT: RPC_URL env required (recommended: private/own Robinhood Chain RPC; default in run.sh is public https://rpc.mainnet.chain.robinhood.com)" >&2; exit 3
fi
exec bash run.sh broadcast
