#!/usr/bin/env bash
# EX-328 Stealcam trap-step launcher. Default = DRY-RUN (forge simulation, no broadcast).
# Verdict is NO-GO: a victim buyer must call steal() in a later transaction; no permissionless profit.
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"
if [[ "${1:-}" == "--broadcast" ]]; then MODE="broadcast"; shift || true; elif [[ "${1:-}" == "--dry-run" ]]; then shift || true; fi

if [[ "$MODE" == "broadcast" ]]; then
  [[ "${CONFIRM_BROADCAST:-}" == "YES_I_UNDERSTAND_EX328_NO_GO" ]] || { echo "ABORT: live broadcast requires CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX328_NO_GO" >&2; exit 2; }
  [[ -n "${PRIVATE_KEY:-}" ]] || { echo "ABORT: PRIVATE_KEY env var required (never commit)" >&2; exit 2; }
fi
[[ -n "${RPC_URL:-}" ]] || { echo "ABORT: RPC_URL env var required" >&2; exit 2; }

CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
[[ "$CHAIN_ID" == "42161" ]] || { echo "ABORT: RPC_URL chain id $CHAIN_ID != 42161" >&2; exit 2; }

STEALCAM="0x2F60c9Cee6450a8090E17a79E3dd2615a1c419EB"
TOKEN_ID="${TOKEN_ID:-19280}"
export TOKEN_ID

# Read-only preflight (no keys required for dry-run)
CODE_SIZE="$(cast code "$STEALCAM" --rpc-url "$RPC_URL" | awk '{print (length($0)-2)/2}')"
OWNER="$(cast call "$STEALCAM" 'ownerOf(uint256)(address)' "$TOKEN_ID" --rpc-url "$RPC_URL")"
PREV="$(cast call "$STEALCAM" 'previousStealPrice(uint256)(uint256)' "$TOKEN_ID" --rpc-url "$RPC_URL" | awk '{print $1}')"
APPROVAL="$(cast call "$STEALCAM" 'getApproved(uint256)(address)' "$TOKEN_ID" --rpc-url "$RPC_URL")"
echo "Preflight: chain=$CHAIN_ID code_bytes=$CODE_SIZE tokenId=$TOKEN_ID owner=$OWNER previousStealPriceWei=$PREV getApproved=$APPROVAL"

if [[ $((CODE_SIZE)) -ne 7404 ]]; then echo "ABORT: unexpected Stealcam code size $CODE_SIZE (expected 7404)" >&2; exit 2; fi

EXTRA=()
if [[ "$MODE" == "dry-run" && -n "${FORK_BLOCK:-}" ]]; then EXTRA+=(--fork-block-number "$FORK_BLOCK"); fi
if [[ "$MODE" == "broadcast" ]]; then
  echo "LIVE BROADCAST MODE (NO-GO gate): attempting seller approve only; requires sender == current owner."
  forge script script/StealcamTrap.s.sol:StealcamTrap --rpc-url "$RPC_URL" --broadcast -vvvv
else
  echo "DRY-RUN MODE: simulating; no transaction will be broadcast."
  DRY_RUN_ONLY=1 forge script script/StealcamTrap.s.sol:StealcamTrap --rpc-url "$RPC_URL" "${EXTRA[@]}" -vvvv
fi
