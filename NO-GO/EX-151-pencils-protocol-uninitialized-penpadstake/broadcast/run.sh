#!/usr/bin/env bash
# EX-151 Pencils Protocol uninitialized PenPadStake (Scroll) - NO-GO dust exploit.
# Default DRY-RUN (forge script simulation). Broadcast requires CONFIRM_BROADCAST=YES and BCAST=YES.
set -euo pipefail
cd "$(dirname "$0")"
MODE="${1:---dry-run}"
: "${RPC_URL:?set RPC_URL (Scroll JSON-RPC; do not commit key-bearing URLs)}"
: "${PRIVATE_KEY:?set PRIVATE_KEY in env (never written to files or logs)}"
echo "Mode: $MODE | chain: Scroll (534352) | warning: verified net profit is dust (<\$0.01), see REPORT.md"
if [ "$MODE" = "--broadcast" ]; then
  if [ "${CONFIRM_BROADCAST:-}" != "YES" ] || [ "${BCAST:-}" != "YES" ]; then
    echo "REFUSING BROADCAST: set CONFIRM_BROADCAST=YES and BCAST=YES only after dry-run review."; exit 2
  fi
  forge script script/PencilsExploit.s.sol --rpc-url "$RPC_URL" --broadcast --legacy -vvvv
else
  forge script script/PencilsExploit.s.sol --rpc-url "$RPC_URL" -vvvv
fi
