#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

RPC_URL="${RPC_URL:-https://mainnet.base.org}"
export RPC_URL
ROUTER="0xB8da0dc565232632281738Bc0237409673D91487"
TREASURY="0xF0932924BFefb6405823D27fc1E53AF0986Ef237"
CONFIRM="YES_I_UNDERSTAND_EX222_NO_GO"

echo "== EX-222 HelmSwap v1.6 fee-floor demo (NO-GO; dry-run default) =="
CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
if [[ "$CHAIN_ID" != "8453" ]]; then echo "ABORT: chain id $CHAIN_ID != 8453"; exit 1; fi

CODE="$(cast code "$ROUTER" --rpc-url "$RPC_URL")"
CODE_SIZE=$(( (${#CODE} - 2) / 2 ))
if [[ "$CODE_SIZE" != "18736" ]]; then echo "ABORT: router code size $CODE_SIZE != 18736"; exit 1; fi

MIN_FEE="$(cast call "$ROUTER" 'minFeeBps()(uint16)' --rpc-url "$RPC_URL" | awk '{print $1}')"
if [[ "$MIN_FEE" != "3" ]]; then echo "ABORT: minFeeBps $MIN_FEE != 3"; exit 1; fi

TREAS="$(cast call "$ROUTER" 'treasury()(address)' --rpc-url "$RPC_URL" | tr -d '\n')"
if [[ "${TREAS:0:2}" != "0x" ]]; then echo "ABORT: treasury call failed"; exit 1; fi
if [[ "${TREAS,,}" != "${TREASURY,,}" ]]; then echo "ABORT: treasury $TREAS != $TREASURY"; exit 1; fi

echo "Preflight OK: chain=8453 router=$ROUTER size=$CODE_SIZE minFeeBps=$MIN_FEE treasury=$TREASURY"
echo "NOTE: published API fee is 25 bps; this router accepts 3 bps. NO-GO because absolute PnL is negative."

if [[ "${CONFIRM_BROADCAST:-}" == "$CONFIRM" ]]; then
  if [[ -z "${PRIVATE_KEY:-}" ]]; then echo "ABORT: PRIVATE_KEY env var required for broadcast"; exit 2; fi
  echo "WARNING: broadcasting the NO-GO demo swap (default 0.001 ETH); this loses pool fee + 3 bps protocol fee."
  forge script script/HelmFeeBypassDemo.s.sol:HelmFeeBypassDemo --rpc-url "$RPC_URL" --broadcast -vvvv
else
  echo "DRY-RUN mode (default). No transaction will be sent."
  echo "To broadcast the demo after reading REPORT.md: CONFIRM_BROADCAST=$CONFIRM PRIVATE_KEY=<env> bash submit.sh"
  forge script script/HelmFeeBypassDemo.s.sol:HelmFeeBypassDemo --rpc-url "$RPC_URL" -vvvv
fi
