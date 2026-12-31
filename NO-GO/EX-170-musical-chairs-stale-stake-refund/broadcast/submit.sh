#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

# Guarded broadcast entrypoint for EX-170 (NO-GO; retained for reproducibility).
# All signer/material comes from environment variables; nothing is written or echoed.
if [[ -z "${RPC_URL:-}" ]]; then
  echo "ABORT: RPC_URL is required (Arbitrum One, chain id 42161)." >&2
  exit 1
fi
if [[ -z "${PRIVATE_KEY:-}" ]]; then
  echo "ABORT: PRIVATE_KEY is required in the environment." >&2
  exit 1
fi
if [[ "${CONFIRM_BROADCAST:-}" != "YES" || "${ALLOW_NOGO_BROADCAST:-}" != "YES" ]]; then
  echo "ABORT: set CONFIRM_BROADCAST=YES and ALLOW_NOGO_BROADCAST=YES to acknowledge NO-GO + signing." >&2
  exit 1
fi
exec ./run.sh --broadcast
