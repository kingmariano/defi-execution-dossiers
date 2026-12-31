#!/usr/bin/env bash
# EX-153 guarded submission wrapper — Matchain (chain id 698), NO-GO package.
# Matchain is a centralized-sequencer L2; no Flashbots/MEV Blocker/builder relay is verified for
# chain 698. Submit via the official/sequencer RPC (or your own private).
# Never put keys in files; PRIVATE_KEY and RPC_URL come from env. Default mode refuses.
set -euo pipefail
cd "$(dirname "$0")"

: "${RPC_URL:?set RPC_URL to a Matchain RPC for preflight (no key in file)}"
: "${PRIVATE_KEY:?set PRIVATE_KEY in env only (never commit)}"
: "${FLIP_ID:?set FLIP_ID to a live active flip id}"
[ "${CONFIRM_BROADCAST:-NO}" = "YES" ] || { echo "ABORT: set CONFIRM_BROADCAST=YES" >&2; exit 1; }
[ "${CONFIRM_NO_GO_OVERRIDE:-NO}" = "YES" ] || { echo "ABORT: EX-153 is NO-GO (no active victim); set CONFIRM_NO_GO_OVERRIDE=YES only after confirming a live third-party flip exists" >&2; exit 1; }

GAME=0xb71348d7035bC86bbb82471d2963789863E64b60
CHAIN=$(cast chain-id --rpc-url "$RPC_URL")
[ "$CHAIN" = "698" ] || { echo "ABORT: wrong chain id $CHAIN (expected 698)" >&2; exit 1; }
ACTIVE=$(cast call $GAME "activeFlipCount()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
[ "$ACTIVE" != "0" ] || { echo "ABORT: activeFlipCount=0; no victim flip" >&2; exit 1; }

echo "Preflight OK: Matchain chain_id=698 activeFlipCount=$ACTIVE FLIP_ID=$FLIP_ID"
echo "Private-mempool note: no verified private relay/builder on chain 698; use a trusted direct/sequencer RPC. Losing attempts revert (only gas lost); retry across blocks. Copycat risk bounded to losing flip race."
read -r -p "Type PRIVATE-BROADCAST to send selective-revert accept via $RPC_URL: " ok
[ "$ok" = "PRIVATE-BROADCAST" ] || { echo "aborted"; exit 1; }
./run.sh --broadcast
