#!/usr/bin/env bash
# EX-363 MarkIt queue snapshot inflation — guarded preflight/dry-run wrapper.
# Default: DRY-RUN only (no signing, no broadcast). Broadcast requires --broadcast AND
# CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX363_NO_GO, and is refused while owner trigger is missing.
set -euo pipefail
cd "$(dirname "$0")"
RPC_URL="${RPC_URL:?set RPC_URL to Base mainnet RPC (env only)}"
MODE="dry-run"
[ "${1:-}" = "--broadcast" ] && MODE="broadcast"
VAULT=0x86F5f2753dAB9a97CCAE9b6F4480eE07cad257d6
FACTORY=0xB86d5c873daaD15817b424f6d55d7641DAbb00E9
USDC=0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913
STUCK=0x7eE717a18900f7785a81BA7b65Ab0B8e3850292F
OWNER=0x3161b79244ca5e128ebfaae7f4a0b56d35900884
[ "$(cast chain-id --rpc-url "$RPC_URL")" = "8453" ] || { echo "ABORT: wrong chain id"; exit 1; }
[ "$(cast codesize "$VAULT" --rpc-url "$RPC_URL")" = "9802" ] || { echo "ABORT: vault code size changed"; exit 1; }
[ "$(cast codesize "$FACTORY" --rpc-url "$RPC_URL")" = "21776" ] || { echo "ABORT: factory code size changed"; exit 1; }
[ "$(cast codesize "$STUCK" --rpc-url "$RPC_URL")" = "11413" ] || { echo "ABORT: market code size changed"; exit 1; }
O=$(cast call "$VAULT" "owner()(address)" --rpc-url "$RPC_URL" | awk '{print $1}'); O="${O,,}"
[ "$O" = "$OWNER" ] || { echo "ABORT: vault owner changed to $O"; exit 1; }
STATE=$(cast call "$STUCK" "state()(uint8)" --rpc-url "$RPC_URL" | awk '{print $1}')
QHEAD=$(cast call "$VAULT" "queueHead()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
QLEN=$(cast call "$VAULT" "withdrawalQueueLength()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
NAV=$(cast call "$VAULT" "currentNAV()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
echo "PREFLIGHT chain=8453 vault=$VAULT state=$STATE queueHead=$QHEAD queueLen=$QLEN nav=$NAV"
if [ "$STATE" = "2" ] && [ "$QHEAD" = "8" ] && [ "$QLEN" = "9" ]; then
  echo "VERDICT NO-GO: stale market 0x7eE7 Open; req8 queued; resolveAndCollect is onlyOwner (0x3161...)."
  echo "No permissionless trigger exists. Refusing deposit/broadcast."
else
  echo "ABORT: pinned state changed (state=$STATE qHead=$QHEAD qLen=$QLEN); re-audit before any action."
  exit 1
fi
if [ "$MODE" = "broadcast" ]; then
  [ "${CONFIRM_BROADCAST:-NO}" = "YES_I_UNDERSTAND_EX363_NO_GO" ] || { echo "ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX363_NO_GO"; exit 1; }
  echo "BROADCAST STILL REFUSED: owner-only trigger missing; no transaction will be sent."
  exit 2
fi
echo "DRY-RUN preflight OK; no transaction signed or broadcast."
