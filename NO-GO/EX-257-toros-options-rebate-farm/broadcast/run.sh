#!/usr/bin/env bash
# EX-257 Toros Options rebate-farm runner. Default = fork dry-run (no broadcast).
set -euo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RPC="${BASE_RPC_URL:-https://base-rpc.publicnode.com}"
PIN="${PIN_BLOCK:-77032820}"
cd "$DIR"
exec forge script src/TorosRebateFarm.s.sol:TorosRebateFarmScript \
  --fork-url "$RPC" --fork-block-number "$PIN" "$@"
