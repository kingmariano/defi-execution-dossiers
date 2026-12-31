#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
: "${RPC_URL:?export RPC_URL (BSC chain 56 RPC)}"
: "${PRIVATE_KEY:?export PRIVATE_KEY (never commit or echo)}"
: "${CONFIRM_BROADCAST:?Set CONFIRM_BROADCAST=YES only after reviewing dry-run output}"
if [ "$CONFIRM_BROADCAST" != "YES" ]; then echo "ABORT: CONFIRM_BROADCAST must equal YES" >&2; exit 1; fi
PRIVATE_RPC_URL="${PRIVATE_RPC_URL:-https://bsc.rpc.blxrbdn.com}"
if [ "$PRIVATE_RPC_URL" = "$RPC_URL" ]; then echo "NOTE: PRIVATE_RPC_URL equals public RPC_URL; use a private BSC route (bloXroute Protect, 48Club, Pancake MEV Guard) to avoid copycats." >&2; fi
./run.sh --preflight-only
if [ -n "${FORK_BLOCK:-}" ]; then
  forge script src/MingJitDrainer.s.sol:MingJitDrainScript --fork-url "$RPC_URL" --fork-block-number "$FORK_BLOCK" --slow -vvvv
else
  forge script src/MingJitDrainer.s.sol:MingJitDrainScript --fork-url "$RPC_URL" --slow -vvvv
fi
echo "Broadcasting single atomic deployment tx via PRIVATE_RPC_URL=$PRIVATE_RPC_URL"
forge script src/MingJitDrainer.s.sol:MingJitDrainScript --rpc-url "$PRIVATE_RPC_URL" --broadcast --slow -vvvv
