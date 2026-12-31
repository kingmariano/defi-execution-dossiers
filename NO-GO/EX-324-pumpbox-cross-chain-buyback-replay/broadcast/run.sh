#!/usr/bin/env bash
# EX-324 dry-run / simulation harness. Does NOT broadcast or sign.
set -euo pipefail
cd "$(dirname "$0")"

: "${RH_RPC_URL:?set RH_RPC_URL to a Robinhood Chain (chainId 4663) RPC}"
FORK_BLOCK="${FORK_BLOCK:-149515562}"

echo "[1/2] Fresh-pin fork tests at block ${FORK_BLOCK} (read-only simulation)"
forge test --fork-url "${RH_RPC_URL}" --fork-block-number "${FORK_BLOCK}" -vv

echo "[2/2] Guarded replay script DRY-RUN (no --broadcast; no key required)"
forge script script/Replay.s.sol --fork-url "${RH_RPC_URL}" --fork-block-number "${FORK_BLOCK}" -vv

echo "Dry-run complete. No transaction was signed or broadcast."
