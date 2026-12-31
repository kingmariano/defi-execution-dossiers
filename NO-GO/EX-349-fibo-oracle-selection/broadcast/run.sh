#!/usr/bin/env bash
# EX-349 guarded launcher: preflight + dry-run default + chain-id/codehash/state checks + confirm gates.
# VERDICT NO-GO: no live victim pool; market dormant 184.65 days; permissionless advance only creates empty rounds.
set -euo pipefail
cd "$(dirname "$0")"

MODE="${1:---dry-run}"
if [[ "$MODE" != "--dry-run" && "$MODE" != "--broadcast" ]]; then
  echo "Usage: $0 [--dry-run|--broadcast]" >&2
  exit 2
fi

MARKET="0x2ddFbB97f2fb00E3BFf66CE42863d831861BB57B"
IMPL="0xaA00CD3e6456FB500781a87705Dd67F48B72be39"
USDC="0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913"
EXPECTED_PROXY_HASH="0xd3336001c75611d9daf38cea38a29784f4b974bc1763c4ae7743e77c5a66a50d"
EXPECTED_IMPL_HASH="0xce9c0c351de3a4e19de4173df46bcdb621ea8befa9ef1a74abec93805dcf80ef"
ROUND_TYPES="getRound(uint256)((uint256,uint40,uint40,uint40,uint256,uint256,uint256,uint256,uint256,uint256,uint16,uint256,uint256,uint256,uint8,uint8,uint8,uint256,uint256,uint256,uint256))"

: "${RPC_URL:?set RPC_URL to a Base mainnet RPC (chain id 8453)}"
BROADCAST_RPC_URL="${BROADCAST_RPC_URL:-$RPC_URL}"

chain_id=$(cast chain-id --rpc-url "$RPC_URL")
if [[ "$chain_id" != "8453" ]]; then
  echo "ABORT: RPC_URL chain id=$chain_id, expected 8453 (Base)" >&2
  exit 1
fi
block=$(cast block-number --rpc-url "$RPC_URL")
proxy_hash=$(cast keccak "$(cast code "$MARKET" --rpc-url "$RPC_URL")")
impl_hash=$(cast keccak "$(cast code "$IMPL" --rpc-url "$RPC_URL")")
if [[ "$proxy_hash" != "$EXPECTED_PROXY_HASH" || "$impl_hash" != "$EXPECTED_IMPL_HASH" ]]; then
  echo "ABORT: codehash mismatch proxy=$proxy_hash impl=$impl_hash" >&2
  exit 1
fi

get_uint() { cast call "$MARKET" "$1" --rpc-url "$RPC_URL" | awk '{print $1}'; }
CUR=$(get_uint "getCurrentEpoch()(uint256)")
SETT=$(get_uint "getSettlementEpoch()(uint256)")
LATEST=$(get_uint "getAdvanceEpoch()(uint256)")
TREAS=$(get_uint "treasuryAccrued()(uint256)")
USDCBAL=$(cast call "$USDC" "balanceOf(address)(uint256)" "$MARKET" --rpc-url "$RPC_URL" | awk '{print $1}')
get_round() { cast call "$MARKET" "$ROUND_TYPES" "$1" --rpc-url "$RPC_URL" | sed 's/\[[^]]*\]//g' | tr -d '()'; }
R_CUR=$(get_round "$CUR")
R_LATEST=$(get_round "$LATEST")
R_SETT=$(get_round "$SETT")
cur_pool=$(echo "$R_CUR" | cut -d',' -f9 | tr -d ' ')
latest_pool=$(echo "$R_LATEST" | cut -d',' -f9 | tr -d ' ')
cur_up=$(echo "$R_CUR" | cut -d',' -f7 | tr -d ' ')
cur_down=$(echo "$R_CUR" | cut -d',' -f8 | tr -d ' ')
latest_up=$(echo "$R_LATEST" | cut -d',' -f7 | tr -d ' ')
latest_down=$(echo "$R_LATEST" | cut -d',' -f8 | tr -d ' ')
cur_status=$(echo "$R_CUR" | cut -d',' -f15 | tr -d ' ')
latest_status=$(echo "$R_LATEST" | cut -d',' -f15 | tr -d ' ')
sett_status=$(echo "$R_SETT" | cut -d',' -f15 | tr -d ' ')

echo "EX-349 preflight"
echo "  chain_id=8453 block=$block market=$MARKET"
echo "  proxy_hash=$proxy_hash impl_hash=$impl_hash"
echo "  state: currentEpoch=$CUR settlementEpoch=$SETT latestCreatedEpoch=$LATEST"
echo "  round $CUR: status=$cur_status totalUp=$cur_up totalDown=$cur_down totalPool=$cur_pool"
echo "  round $LATEST: status=$latest_status totalUp=$latest_up totalDown=$latest_down totalPool=$latest_pool"
echo "  settlementEpoch round status=$sett_status; market USDC=$USDCBAL treasuryAccrued=$TREAS"
echo "  NO-GO: market dormant since block 47929754 (2026-06-28T12:14:15Z, 184.65 days); no live victim pool;"
echo "         attacker self-betting both sides loses 5% fee; cannot manufacture a counterparty."

STEP="${STEP_CODE:-0}"
if [[ "$MODE" == "--dry-run" ]]; then
  echo "  mode=DRY_RUN (no broadcast). Running read-only forge script..."
  DRY_RUN=1 STEP_CODE=0 forge script script/EX349Exploit.s.sol:EX349Exploit --rpc-url "$RPC_URL" -vvv
  echo "DRY-RUN complete. No transaction broadcast. No extractable profit exists at current state."
  exit 0
fi

# Broadcast gates — NO-GO.
: "${PRIVATE_KEY:?set PRIVATE_KEY for --broadcast}"
if [[ "${CONFIRM_BROADCAST:-}" != "YES_I_UNDERSTAND" ]]; then
  echo "ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND to broadcast" >&2
  exit 1
fi
if [[ "${ACKNOWLEDGE_NO_GO:-}" != "YES_I_UNDERSTAND_NO_VICTIM_POOL" ]]; then
  echo "ABORT: verdict NO-GO (no victim pool). Set ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_NO_VICTIM_POOL AND CONFIRM_BROADCAST=YES_I_UNDERSTAND to override (not recommended)." >&2
  exit 1
fi
if ! [[ "$STEP" =~ ^[1-4]$ ]]; then
  echo "ABORT: set STEP_CODE=1(advance)/2(bet)/3(transition)/4(claim) for broadcast" >&2
  exit 1
fi
if [[ "$STEP" == "3" ]]; then
  EPOCH="${EPOCH:?set EPOCH for transition}"
  R_EP=$(get_round "$EPOCH")
  e_up=$(echo "$R_EP" | cut -d',' -f7 | tr -d ' ')
  e_down=$(echo "$R_EP" | cut -d',' -f8 | tr -d ' ')
  if [[ "${e_up:-0}" == "0" || "${e_down:-0}" == "0" ]]; then
    echo "ABORT: round $EPOCH has no two-sided victim pool (totalUp=$e_up totalDown=$e_down); NO-GO." >&2
    exit 1
  fi
fi
if [[ "$STEP" == "2" ]]; then
  EPOCH="${EPOCH:?set EPOCH for bet}"
  R_EP=$(get_round "$EPOCH")
  e_status=$(echo "$R_EP" | cut -d',' -f15 | tr -d ' ')
  if [[ "$e_status" != "1" ]]; then
    echo "ABORT: round $EPOCH status=$e_status is not Open; advance first (STEP_CODE=1) or choose open round." >&2
    exit 1
  fi
fi
bcast_chain=$(cast chain-id --rpc-url "$BROADCAST_RPC_URL")
if [[ "$bcast_chain" != "8453" ]]; then
  echo "ABORT: BROADCAST_RPC_URL chain id=$bcast_chain expected 8453" >&2
  exit 1
fi
echo "  broadcast_rpc=$BROADCAST_RPC_URL (Base OP Stack sequencer; no public mempool)"
echo "  CONFIRM_BROADCAST accepted; executing STEP_CODE=$STEP..."
DRY_RUN=0 STEP_CODE="$STEP" forge script script/EX349Exploit.s.sol:EX349Exploit \
  --rpc-url "$BROADCAST_RPC_URL" --broadcast -vvv
echo "BROADCAST complete (NO-GO advisory: no victim pool exists; any bet on an empty round is one-sided and refundable only via cancel)."
