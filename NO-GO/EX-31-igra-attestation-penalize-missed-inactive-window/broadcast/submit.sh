#!/usr/bin/env bash
# EX-31 Igra Attestation — guarded preflight / dry-run / broadcast entry point.
# Default mode is dry-run (forge script WITHOUT --broadcast). No keys are printed or written.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MODE="dryrun"
for arg in "$@"; do
  case "$arg" in
    --preflight) MODE="preflight" ;;
    --dry-run|--simulate) MODE="dryrun" ;;
    --broadcast) MODE="broadcast" ;;
    -h|--help)
      echo "Usage: RPC_URL=... ATTESTER=... L2_BLOCK_NUMBER=... NEXT_WINDOW_DAA_SCORE=... DAA_SCORE_DELTA=... ./submit.sh [--preflight|--dry-run|--broadcast]"
      exit 0
      ;;
    *) echo "Unknown argument: $arg" >&2; exit 2 ;;
  esac
done

sanitize() { sed -E 's#https?://[^[:space:]"'"'"']+#<rpc-url>#g'; }

: "${RPC_URL:?set RPC_URL}"
: "${ATTESTER:?set ATTESTER}"
: "${L2_BLOCK_NUMBER:?set L2_BLOCK_NUMBER}"
: "${NEXT_WINDOW_DAA_SCORE:?set NEXT_WINDOW_DAA_SCORE}"
: "${DAA_SCORE_DELTA:?set DAA_SCORE_DELTA}"

DIAMOND="0xc24Df70E408739aeF6bF594fd41db4632dF49188"
EXPECTED_CHAIN="38833"

CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
if [ "$CHAIN_ID" != "$EXPECTED_CHAIN" ]; then
  echo "ABORT: RPC chain id is $CHAIN_ID, expected $EXPECTED_CHAIN" >&2
  exit 1
fi

DIAMOND_CODE="$(cast code "$DIAMOND" --rpc-url "$RPC_URL")"
CODE_LEN="${#DIAMOND_CODE}"
if [ "$CODE_LEN" -le 2 ]; then
  echo "ABORT: no code at Igra Attestation Diamond $DIAMOND" >&2
  exit 1
fi

STATUS="$(cast call "$DIAMOND" 'getAttesterState(address)(uint64,uint64,uint8)' "$ATTESTER" --rpc-url "$RPC_URL" | tail -n 1 | tr -d '[:space:]')"
echo "preflight: chain=$CHAIN_ID block=$(cast block-number --rpc-url "$RPC_URL") attester=$ATTESTER status=$STATUS"
if [ "$STATUS" != "1" ]; then
  echo "ABORT: attester is not Active now (status $STATUS); penalizeMissed reverts AttesterNotActive" >&2
  exit 1
fi

DATA="$(cast calldata 'penalizeMissed(address,uint32,uint64,uint32)' "$ATTESTER" "$L2_BLOCK_NUMBER" "$NEXT_WINDOW_DAA_SCORE" "$DAA_SCORE_DELTA")"
CALL_FROM="${SENDER:-0x000000000000000000000000000000000000ABcD}"
set +e
PREFLIGHT_OUT="$(cast call "$DIAMOND" --data "$DATA" --from "$CALL_FROM" --rpc-url "$RPC_URL" 2>&1)"
PREFLIGHT_RC=$?
set -e
if [ "$PREFLIGHT_RC" -ne 0 ]; then
  echo "ABORT: penalizeMissed preflight call reverted; no broadcast attempted:" >&2
  printf '%s\n' "$PREFLIGHT_OUT" | sanitize | head -n 6 >&2
  exit 1
fi
echo "preflight: eth_call OK (calldata selector ${DATA:0:10}); simulated return ${PREFLIGHT_OUT:0:66}"

if [ "$MODE" = "preflight" ]; then
  echo "preflight: OK. Dry-run/broadcast not requested."
  exit 0
fi

: "${PRIVATE_KEY:?set PRIVATE_KEY (never printed)}"

if [ "$MODE" = "broadcast" ]; then
  if [ "${CONFIRM_BROADCAST:-}" != "YES_BROADCAST_38833_IGRA" ]; then
    echo "ABORT: broadcast requires CONFIRM_BROADCAST=YES_BROADCAST_38833_IGRA" >&2
    exit 1
  fi
  echo "broadcast: confirmation gate accepted; submitting via forge script (RPC URLs hidden)"
else
  echo "dry-run: simulating via forge script without --broadcast (nothing is sent)"
fi

export RPC_URL PRIVATE_KEY ATTESTER L2_BLOCK_NUMBER NEXT_WINDOW_DAA_SCORE DAA_SCORE_DELTA
cd "$SCRIPT_DIR"
if [ "$MODE" = "broadcast" ]; then
  forge script script/PenalizeMissed.s.sol:PenalizeMissedScript --rpc-url "$RPC_URL" --broadcast -vv
else
  forge script script/PenalizeMissed.s.sol:PenalizeMissedScript --rpc-url "$RPC_URL" -vv
fi
