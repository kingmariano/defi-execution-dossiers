#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
: "${RPC_URL:?export RPC_URL (Base chain 8453 RPC)}"
: "${PRIVATE_KEY:?export PRIVATE_KEY (funded Base EOA key; never commit)}"
: "${CONFIRM_BROADCAST:?Set CONFIRM_BROADCAST=YES only after reviewing dry-run output}"
if [ "$CONFIRM_BROADCAST" != "YES" ]; then echo "ABORT: CONFIRM_BROADCAST must equal YES" >&2; exit 1; fi
PRIVATE_RPC_URL="${PRIVATE_RPC_URL:-https://mainnet.base.org}"
if [ "$PRIVATE_RPC_URL" = "$RPC_URL" ]; then
  echo "NOTE: Base has no public P2P mempool; direct sequencer submission is acceptable, but a reputable private-submission RPC/own node reduces provider visibility. Set PRIVATE_RPC_URL accordingly." >&2
fi
./run.sh --preflight-only
export K="${K:-2}"
if [ -n "${FORK_BLOCK:-}" ]; then
  forge script src/KwentaDrain.s.sol:KwentaDrainScript --fork-url "$RPC_URL" --fork-block-number "$FORK_BLOCK" --slow -vvvv
else
  forge script src/KwentaDrain.s.sol:KwentaDrainScript --fork-url "$RPC_URL" --slow -vvvv
fi
echo "Broadcasting deploy + exploit txs via PRIVATE_RPC_URL=$PRIVATE_RPC_URL (K=$K)"
forge script src/KwentaDrain.s.sol:KwentaDrainScript --rpc-url "$PRIVATE_RPC_URL" --broadcast --slow -vvvv
