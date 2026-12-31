#!/usr/bin/env bash
# EX-50 guarded launcher: preflight + dry-run default + chain-id check + confirm gate.
# VERDICT NO-GO: settlement frozen at epoch 359; requestRedeem burns shares into a
# stuck request. Broadcast is double-gated and documented as unsafe.
set -euo pipefail
cd "$(dirname "$0")"

MODE="${1:---dry-run}"
if [[ "$MODE" != "--dry-run" && "$MODE" != "--broadcast" ]]; then
  echo "Usage: $0 [--dry-run|--broadcast]" >&2
  exit 2
fi

VAULT="0x82b394c5d4eaC1b9755Eb33bF70AD6D08B2d59f4"
USDC="0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913"
KEEPER="0x38B3Ed1018AEf0590D0fBf54a2fe3C2c78F99e5a"
EXPECTED_VAULT_CODEHASH="0x8de949b3e3ec176202b419bb2191e5a49c7f6267725c1a55dd8381681fe7a0ad"
EXPECTED_CORE_FACET_HASH="0x6feaf7361766e0af967e59a123517438bcc88dd624739fcb59fd632d3c4c1cfb"
EXPECTED_SETTLE_FACET_HASH="0x56a4e0affd2e3946a726f30b33ecd8d2acbd00e01f08acdd9e7cc3967b7e9b6b"
CORE_FACET="0x34d0639958d6ba009f6C870A2BC7c94217045E45"
SETTLE_FACET="0x31B2BF6215Cd0bf4764B64dc6ECf87c3392861d8"

: "${RPC_URL:?set RPC_URL to a Base mainnet RPC}"
BROADCAST_RPC_URL="${BROADCAST_RPC_URL:-https://mainnet.base.org}"

chain_id=$(cast chain-id --rpc-url "$RPC_URL")
if [[ "$chain_id" != "8453" ]]; then
  echo "ABORT: RPC_URL chain id=$chain_id, expected 8453 (Base)" >&2
  exit 1
fi
block=$(cast block-number --rpc-url "$RPC_URL")

vh=$(cast keccak "$(cast code "$VAULT" --rpc-url "$RPC_URL")")
ch=$(cast keccak "$(cast code "$CORE_FACET" --rpc-url "$RPC_URL")")
sh=$(cast keccak "$(cast code "$SETTLE_FACET" --rpc-url "$RPC_URL")")
if [[ "$vh" != "$EXPECTED_VAULT_CODEHASH" || "$ch" != "$EXPECTED_CORE_FACET_HASH" || "$sh" != "$EXPECTED_SETTLE_FACET_HASH" ]]; then
  echo "ABORT: codehash mismatch vault=$vh core=$ch settle=$sh" >&2
  exit 1
fi

EPOCH=$(cast call "$VAULT" "getCurrentEpoch()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
SETTLED=$(cast call "$VAULT" "roundData(uint256)(uint256,uint256,uint256,uint256,uint256,bool,uint256,uint256,uint256)" "$EPOCH" --rpc-url "$RPC_URL" | sed -n '6p')
if [[ "$SETTLED" == "true" ]]; then
  echo "ABORT: current epoch $EPOCH is already settled; dossier state changed" >&2
  exit 1
fi
LAST359=$(cast call "$VAULT" "roundData(uint256)(uint256,uint256,uint256,uint256,uint256,bool,uint256,uint256,uint256)" 359 --rpc-url "$RPC_URL" | sed -n '6p')
if [[ "$LAST359" != "true" ]]; then
  echo "ABORT: epoch 359 no longer settled; unexpected state" >&2
  exit 1
fi

PRICE=$(cast call "$VAULT" "convertToAssets(uint256)(uint256)" 1000000 --rpc-url "$RPC_URL" | awk '{print $1}')
EXITCOST=$(cast call "$VAULT" "exitCost()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
FEERATE=$(cast call "$VAULT" "performanceFee()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')

SETTLE_FROZEN=0
if settle_err=$(cast call "$VAULT" "onRoundSettled(uint256)" "$EPOCH" --from "$KEEPER" --rpc-url "$RPC_URL" 2>&1 >/dev/null); then
  SETTLE_STATUS="keeper eth_call SUCCEEDS (still keeper-only; keeper inactive ~179 epochs)"
else
  SETTLE_FROZEN=1
  SETTLE_STATUS="keeper eth_call REVERTS: $(echo "$settle_err" | head -1)"
fi

if [[ -z "${OWNER_ADDRESS:-}" ]]; then
  echo "ABORT: set OWNER_ADDRESS to the share owner (or approved operator broadcast key)" >&2
  exit 1
fi
if [[ -z "${FRESH_CONTROLLER:-}" ]]; then
  echo "ABORT: set FRESH_CONTROLLER to a fresh address != OWNER_ADDRESS" >&2
  exit 1
fi
OWNER_SHARES=$(cast call "$VAULT" "balanceOf(address)(uint256)" "$OWNER_ADDRESS" --rpc-url "$RPC_URL" | awk '{print $1}')
SHARES="${SHARES:-$OWNER_SHARES}"
if (( SHARES <= 0 || SHARES > OWNER_SHARES )); then
  echo "ABORT: SHARES=$SHARES invalid for owner balance=$OWNER_SHARES" >&2
  exit 1
fi

echo "EX-50 preflight"
echo "  chain_id=8453 block=$block"
echo "  vault=$VAULT epoch=$EPOCH current_epoch_settled=$SETTLED last_settled_epoch=359"
echo "  share_price_1e6=$PRICE exitCost_units=$EXITCOST performanceFee=$FEERATE"
echo "  owner=$OWNER_ADDRESS shares=$OWNER_SHARES requested_shares=$SHARES fresh_controller=$FRESH_CONTROLLER"
echo "  settlement_gate: $SETTLE_STATUS"
echo "  NO-GO: settlement frozen / keeper-only; requestRedeem burns shares into an unprocessable request."

if [[ "$MODE" == "--dry-run" ]]; then
  echo "  mode=DRY_RUN (no broadcast). Running forge script simulation..."
  DRY_RUN=1 OWNER_ADDRESS="$OWNER_ADDRESS" FRESH_CONTROLLER="$FRESH_CONTROLLER" SHARES="$SHARES" \
    forge script script/EX50RequestRedeem.s.sol:EX50RequestRedeem --rpc-url "$RPC_URL" -vvv
  echo "DRY-RUN complete. No transaction broadcast. Request would remain unsettled and unclaimable."
  exit 0
fi

# Broadcast mode gates
: "${PRIVATE_KEY:?set PRIVATE_KEY for --broadcast}"
if [[ "${CONFIRM_BROADCAST:-}" != "YES_I_UNDERSTAND" ]]; then
  echo "ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND to broadcast" >&2
  exit 1
fi
if [[ "$SETTLE_FROZEN" == "1" && "${ACKNOWLEDGE_NO_GO:-}" != "YES_I_UNDERSTAND_SETTLEMENT_FROZEN" ]]; then
  echo "ABORT: settlement is frozen. Set ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_SETTLEMENT_FROZEN AND CONFIRM_BROADCAST=YES_I_UNDERSTAND to override (NOT RECOMMENDED; burns shares into stuck request)." >&2
  exit 1
fi
bcast_chain=$(cast chain-id --rpc-url "$BROADCAST_RPC_URL")
if [[ "$bcast_chain" != "8453" ]]; then
  echo "ABORT: BROADCAST_RPC_URL chain id=$bcast_chain expected 8453" >&2
  exit 1
fi
echo "  broadcast_rpc=$BROADCAST_RPC_URL (Base sequencer; no public mempool)"
echo "  CONFIRM_BROADCAST accepted; broadcasting requestRedeem..."
DRY_RUN=0 forge script script/EX50RequestRedeem.s.sol:EX50RequestRedeem \
  --rpc-url "$BROADCAST_RPC_URL" --broadcast -vvv
echo "BROADCAST complete (shares burned into epoch request; settlement remains frozen/keeper-only)."
