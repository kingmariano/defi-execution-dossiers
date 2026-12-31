#!/usr/bin/env bash
# Explicit guarded broadcast wrapper for EX-257.
set -euo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [ "${EXPLICIT_BROADCAST:-}" != "YES" ] || [ "${CONFIRM_EX_257:-}" != "YES" ]; then
  echo "Refusing to broadcast: set EXPLICIT_BROADCAST=YES and CONFIRM_EX_257=YES" >&2
  exit 2
fi
if [ -z "${PRIVATE_KEY:-}" ]; then
  echo "Refusing to broadcast: PRIVATE_KEY is not set in the environment" >&2
  exit 2
fi
RPC="${BASE_RPC_URL:-https://base-rpc.publicnode.com}"
PIN="${PIN_BLOCK:-77032820}"
cd "$DIR"
exec forge script src/TorosRebateFarm.s.sol:TorosRebateFarmScript \
  --fork-url "$RPC" --fork-block-number "$PIN" --broadcast
