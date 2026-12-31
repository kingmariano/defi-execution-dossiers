#!/usr/bin/env bash
# Dry-run only: fork proof at pinned Ethereum block; optional script simulation with user's funded env key.
# Never broadcasts (no --broadcast flag in this script).
set -euo pipefail
cd "$(dirname "$0")"
: "${RPC_URL:?export RPC_URL to an Ethereum mainnet RPC endpoint}"
PIN="${PIN:-26702400}"
if [ "$PIN" = "latest" ]; then
  FORK_ARGS=(--fork-url "$RPC_URL")
else
  FORK_ARGS=(--fork-url "$RPC_URL" --fork-block-number "$PIN")
fi
echo "== 1/2 fork proof at Ethereum block $PIN =="
forge test "${FORK_ARGS[@]}" -vv
if [ -n "${PRIVATE_KEY:-}" ]; then
  echo "== 2/2 forge script simulation (no --broadcast) =="
  forge script script/DeHiveSweep.s.sol "${FORK_ARGS[@]}" -vvvv
else
  echo "PRIVATE_KEY unset: skipped script simulation (fork proof above is the dry-run)."
fi
echo "Dry-run complete. NO-GO economics: do not broadcast without reviewing README.md."
