#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

RPC_URL="${RPC_URL:-https://ethereum.publicnode.com}"
export RPC_URL
S="0x3Aad97E5a91b8e43b7Dc830aCEb004307678795E"
SAFE="0xF2DBC9404e7e4dA11c3BaAAb876a77526e648E91"
CONFIRM="YES_I_UNDERSTAND_EX225_NO_GO"
SCRIPT="script/PennysiaSettlementDemo.s.sol:PennysiaSettlementDemo"

echo "== EX-225 PennysiaSettlement arbitrary-call (NO-GO; dry-run default) =="
CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
if [[ "$CHAIN_ID" != "1" ]]; then echo "ABORT: chain id $CHAIN_ID != 1"; exit 1; fi

CODE="$(cast code "$S" --rpc-url "$RPC_URL")"
SIZE=$(( (${#CODE} - 2) / 2 ))
if [[ "$SIZE" != "18818" ]]; then echo "ABORT: Settlement code size $SIZE != 18818"; exit 1; fi

OWNER="$(cast call "$S" 'owner()(address)' --rpc-url "$RPC_URL" | tr -d '\n')"
if [[ "${OWNER,,}" != "${SAFE,,}" ]]; then echo "ABORT: owner changed: $OWNER"; exit 1; fi
SWAP="$(cast call "$S" 'swapEnabled()(bool)' --rpc-url "$RPC_URL" | awk '{print $1}')"
SODAX="$(cast call "$S" 'sodaxOpenEnabled()(bool)' --rpc-url "$RPC_URL" | awk '{print $1}')"
THRESH="$(cast call "$SAFE" 'getThreshold()(uint256)' --rpc-url "$RPC_URL" | awk '{print $1}')"
if [[ "$SWAP" != "false" || "$SODAX" != "false" ]]; then
  echo "ABORT: state changed (swapEnabled=$SWAP sodaxOpenEnabled=$SODAX) - re-audit before any action"; exit 1
fi
if [[ "$THRESH" != "3" ]]; then echo "ABORT: Safe threshold changed: $THRESH"; exit 1; fi
echo "Preflight OK: chain=1 Settlement=$S size=18818 owner=$SAFE threshold=$THRESH swapEnabled=false sodaxOpenEnabled=false"
echo "VERDICT NO-GO: executeSwap reverts SwapDisabled; no permissionless re-enable path; no approved+funded victim."

if [[ "${CONFIRM_BROADCAST:-}" == "$CONFIRM" ]]; then
  if [[ -z "${PRIVATE_KEY:-}" ]]; then echo "ABORT: PRIVATE_KEY env var required for broadcast"; exit 2; fi
  echo "WARNING: armed branch will still refuse while swapEnabled=false."
  forge script "$SCRIPT" --rpc-url "$RPC_URL" --broadcast -vvvv
else
  echo "DRY-RUN mode (default). No transaction will be sent."
  echo "To simulate armed path (will refuse while disabled): CONFIRM_BROADCAST=$CONFIRM PRIVATE_KEY=<env> bash submit.sh"
  forge script "$SCRIPT" --rpc-url "$RPC_URL" -vvvv
fi
