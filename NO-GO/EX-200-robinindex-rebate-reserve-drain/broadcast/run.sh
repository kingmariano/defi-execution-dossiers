#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
MODE="${1:---dry-run}"
if [ "$MODE" = "--broadcast" ] || [ "$MODE" = "broadcast" ]; then
  exec bash ./submit.sh
fi
# Default: read-only preflight + fork proof against pinned block. No key required.
export RPC_URL="${RPC_URL:-https://robinhood.drpc.org}"
PIN_BLOCK="${PIN_BLOCK:-145890649}"
python3 ./preflight.py
echo "$MODE: running fork proof on block ${PIN_BLOCK} (no broadcast) ..."
forge test --fork-url "$RPC_URL" --fork-block-number "$PIN_BLOCK" --match-test test_exploit_helper_atomic -vv
echo "DRY-RUN COMPLETE: no transaction signed or broadcast."
