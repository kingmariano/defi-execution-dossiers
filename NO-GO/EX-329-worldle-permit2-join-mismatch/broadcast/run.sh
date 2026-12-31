#!/usr/bin/env bash
# EX-329 Worldle drain launcher. Default = DRY-RUN (forge simulation, no broadcast).
# Verdict is NO-GO because live realizable value is below $5. Broadcast requires explicit confirmation.
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"
if [[ "${1:-}" == "--broadcast" ]]; then MODE="broadcast"; shift || true; elif [[ "${1:-}" == "--dry-run" ]]; then shift || true; fi

if [[ "$MODE" == "broadcast" ]]; then
  [[ "${CONFIRM_BROADCAST:-}" == "YES_I_UNDERSTAND_EX329_NO_GO" ]] || { echo "ABORT: live broadcast requires CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX329_NO_GO" >&2; exit 2; }
  [[ -n "${PRIVATE_KEY:-}" ]] || { echo "ABORT: PRIVATE_KEY env var required (never commit)" >&2; exit 2; }
fi
[[ -n "${RPC_URL:-}" ]] || { echo "ABORT: RPC_URL env var required" >&2; exit 2; }

CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
[[ "$CHAIN_ID" == "480" ]] || { echo "ABORT: RPC_URL chain id $CHAIN_ID != 480" >&2; exit 2; }

ROYALE="0x03D6ec933E452283a0CaC468F487F327d1baE9ba"
WLD="0x2cFc85d8E48F8EAB294be644d9E25C3030863003"
TARGET_TOKEN="${TARGET_TOKEN:-$WLD}"
AMOUNT="${AMOUNT:-7000000000000000000}"
PERMIT_NONCE="${PERMIT_NONCE:-0}"
export TARGET_TOKEN AMOUNT PERMIT_NONCE

# Read-only preflight
WLD_BAL="$(cast call "$WLD" 'balanceOf(address)(uint256)' "$ROYALE" --rpc-url "$RPC_URL" | awk '{print $1}')"
CODE_SIZE="$(cast code "$ROYALE" --rpc-url "$RPC_URL" | awk '{print (length($0)-2)/2}')"
echo "Preflight: chain=$CHAIN_ID royale_code_bytes=$CODE_SIZE royale_WLD_wei=$WLD_BAL target=$TARGET_TOKEN amount=$AMOUNT permitNonce=$PERMIT_NONCE"
if [[ $((CODE_SIZE)) -ne 9668 ]]; then echo "ABORT: Royale code size $CODE_SIZE != 9668" >&2; exit 2; fi

EXTRA=()
if [[ "$MODE" == "dry-run" && -n "${FORK_BLOCK:-}" ]]; then EXTRA+=(--fork-block-number "$FORK_BLOCK"); fi
if [[ "$MODE" == "broadcast" ]]; then
  echo "LIVE BROADCAST MODE (NO-GO override): broadcasting via RPC_URL; World Chain has no private mempool."
  forge script script/WorldleDrain.s.sol:WorldleDrain --rpc-url "$RPC_URL" --broadcast -vvvv
else
  echo "DRY-RUN MODE: simulating on pinned fork/RPC; no transaction will be broadcast."
  DRY_RUN_ONLY=1 forge script script/WorldleDrain.s.sol:WorldleDrain --rpc-url "$RPC_URL" "${EXTRA[@]}" -vvvv
fi
