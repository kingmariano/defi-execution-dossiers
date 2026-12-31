#!/usr/bin/env bash
# Guarded EX-185 launcher (NO-GO package; reproducible live capture path).
# Default mode = DRY RUN simulation. Broadcast requires CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX185.
set -euo pipefail
cd "$(dirname "$0")"

: "${RPC_URL:?set RPC_URL to a Robinhood Chain (4663) RPC}"
ARENA=0x097AcFfB2B247d9492983b3eb1F4a57820D1BAD1
PFWA=0xa934bA4F59070149d37A93F8A002Af79BAe35563
EXPECTED_CODEHASH=0x17d4fe7feccc8418460316267d8dccb6646460e4f4d7af2cbd847854a41d586a

CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
if [ "$CHAIN_ID" != "4663" ]; then echo "ABORT: chain id $CHAIN_ID != 4663" >&2; exit 1; fi
CODEHASH="$(cast keccak "$(cast code "$ARENA" --rpc-url "$RPC_URL")")"
if [ "$CODEHASH" != "$EXPECTED_CODEHASH" ]; then echo "ABORT: Arena codehash $CODEHASH != $EXPECTED_CODEHASH" >&2; exit 1; fi

STAGE="${STAGE:-1}"
POT0="$(cast call "$ARENA" 'pot(uint256)(uint256)' 0 --rpc-url "$RPC_URL" | awk '{print $1}')"
ETHBAL="$(cast balance "$ARENA" --rpc-url "$RPC_URL")"
CR="$(cast call "$ARENA" 'currentRound()(uint256)' --rpc-url "$RPC_URL" | awk '{print $1}')"
echo "EX-185 preflight: chain=4663 stage=$STAGE currentRound=$CR pot0=$POT0 arena_eth=$ETHBAL codehash=$CODEHASH"
if [ "$STAGE" = "1" ]; then
  [ "$POT0" != "0" ] || { echo "ABORT: pot(0)=0; opportunity already settled/taken" >&2; exit 1; }
  [ "$(cast call "$ARENA" 'playerCount(uint256)(uint256)' 0 --rpc-url "$RPC_URL" | awk '{print $1}')" = "0" ] || { echo "ABORT: round 0 has players" >&2; exit 1; }
  echo "NOTE: settle(0,100)+play(0.001 ETH) must land in the same round; run near the end of the current round (roundEnd $CR = $(cast call "$ARENA" 'roundEnd(uint256)(uint256)' "$CR" --rpc-url "$RPC_URL" | awk '{print $1}'))."
else
  : "${ROUND:?set ROUND to the round played in stage 1}"
  echo "Stage 2 waits for round $ROUND end + SETTLE_DELAY (900s); claim window is 7 days."
fi

if [ "${CONFIRM_BROADCAST:-}" = "YES_I_UNDERSTAND_EX185" ]; then
  case "$RPC_URL" in
    *publicnode.com*|*drpc.org*|*mainnet.chain.robinhood.com*|*blockreq.com*|*blockvectra.com*|*daybreak-rpc.network*)
      if [ "${ALLOW_PUBLIC_RPC:-}" != "YES_I_UNDERSTAND" ]; then
        echo "ABORT: use a private/trusted Robinhood chain RPC for broadcast (or set ALLOW_PUBLIC_RPC=YES_I_UNDERSTAND)" >&2; exit 1
      fi;;
  esac
  : "${PRIVATE_KEY:?set PRIVATE_KEY in env (never commit)}"
  echo "BROADCASTING EX-185 stage $STAGE (NO-GO economics: max net ~$2.97 < $5; loss of stake/gas possible)."
  DRY_RUN=0 STAGE="$STAGE" ROUND="${ROUND:-0}" forge script script/Ex185Capture.s.sol:Ex185Capture --rpc-url "$RPC_URL" --broadcast -vvvv
else
  echo "DRY RUN (no --broadcast). Simulating preflight/plan..."
  DRY_RUN=1 STAGE="$STAGE" ROUND="${ROUND:-0}" forge script script/Ex185Capture.s.sol:Ex185Capture --rpc-url "$RPC_URL" -vvvv
  echo "Dry run complete. Broadcast only with CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX185 bash submit.sh (NO-GO economics)."
fi
