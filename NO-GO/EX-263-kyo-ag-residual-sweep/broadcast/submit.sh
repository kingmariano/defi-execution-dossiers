#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
: "${RPC_URL:?export RPC_URL (Robinhood Chain 4663 RPC)}"
: "${PRIVATE_KEY:?export PRIVATE_KEY (funded gas key; never commit)}"
: "${CONFIRM_BROADCAST:?Set CONFIRM_BROADCAST=YES only after review}"
if [ "$CONFIRM_BROADCAST" != "YES" ]; then echo "ABORT: CONFIRM_BROADCAST must equal YES" >&2; exit 1; fi
PRIVATE_RPC_URL="${PRIVATE_RPC_URL:-https://rpc.mainnet.chain.robinhood.com}"
echo "WARNING: EX-263 is NO-GO economically (gross <= \$0.08, all-in net negative before bridge). Broadcasting is for audit reproducibility only."
./run.sh --preflight-only
if [ -n "${FORK_BLOCK:-}" ]; then
  forge script src/KyoSweep.s.sol:KyoSweepScript --fork-url "$RPC_URL" --fork-block-number "$FORK_BLOCK" --slow -vvvv
else
  forge script src/KyoSweep.s.sol:KyoSweepScript --fork-url "$RPC_URL" --slow -vvvv
fi
echo "Broadcasting via PRIVATE_RPC_URL=$PRIVATE_RPC_URL (Robinhood Orbit single sequencer; no public P2P mempool)"
forge script src/KyoSweep.s.sol:KyoSweepScript --rpc-url "$PRIVATE_RPC_URL" --broadcast --slow -vvvv
