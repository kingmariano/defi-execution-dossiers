#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
: "${RPC_URL:?export RPC_URL (Fantom Opera chain 250 RPC)}"
: "${PRIVATE_KEY:?export PRIVATE_KEY (never commit or echo)}"
: "${CONFIRM_BROADCAST:?Set CONFIRM_BROADCAST=YES only after reviewing dry-run output}"
if [ "$CONFIRM_BROADCAST" != "YES" ]; then echo "ABORT: CONFIRM_BROADCAST must equal YES" >&2; exit 1; fi

# Re-run all preflight checks and simulation first (no broadcast inside run.sh).
./run.sh --preflight-only
if [ -n "${FORK_BLOCK:-}" ]; then
  forge script src/ZapDrainer.s.sol:DarkMatterZapDrainScript --fork-url "$RPC_URL" --fork-block-number "$FORK_BLOCK" --slow -vvvv
else
  forge script src/ZapDrainer.s.sol:DarkMatterZapDrainScript --fork-url "$RPC_URL" --slow -vvvv
fi
echo "Broadcasting single atomic deployment tx to Fantom Opera via RPC_URL (no verified private relay; use own node/direct RPC)."
forge script src/ZapDrainer.s.sol:DarkMatterZapDrainScript --rpc-url "$RPC_URL" --broadcast --slow -vvvv
