#!/usr/bin/env bash
# EX-112 BBBFi Launchpad - guarded launcher (XDC Network / chain id 50).
# Default = DRY-RUN (forge simulation, no broadcast).
# Live broadcast requires: --broadcast AND CONFIRM_BROADCAST=YES AND PRIVATE_RPC_URL.
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"
if [[ "${1:-}" == "--broadcast" ]]; then MODE="broadcast"; shift || true; elif [[ "${1:-}" == "--dry-run" ]]; then shift || true; fi
if [[ "$MODE" == "broadcast" ]]; then
  [[ "${CONFIRM_BROADCAST:-}" == "YES" ]] || { echo "ABORT: live broadcast requires CONFIRM_BROADCAST=YES" >&2; exit 2; }
  [[ -n "${PRIVATE_RPC_URL:-}" ]] || { echo "ABORT: live broadcast requires PRIVATE_RPC_URL (own/validator XDC node; no verified public private-mempool relay)" >&2; exit 2; }
fi
[[ -n "${PRIVATE_KEY:-}" ]] || { echo "ABORT: PRIVATE_KEY env var required (never commit it)" >&2; exit 2; }
[[ -n "${RPC_URL:-}" ]] || { echo "ABORT: RPC_URL env var required for preflight/read/simulation" >&2; exit 2; }

CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
[[ "$CHAIN_ID" == "50" ]] || { echo "ABORT: RPC_URL chain id is $CHAIN_ID, expected 50 (XDC)" >&2; exit 2; }

PUMP_HASH="$(cast code 0x2E24BFdE1EEDa0F1EA3E57Ba7Ff10ac6516ab5Ec --rpc-url "$RPC_URL" | cast keccak)"
[[ "$PUMP_HASH" == "0x5f8a24a4994b1a888df8043057db7a9c5489f91df760a97bc64bc31607de816f" ]] || { echo "ABORT: BBBPumpFun bytecode hash changed: $PUMP_HASH" >&2; exit 2; }

SENDER="$(cast wallet address --private-key "$PRIVATE_KEY")"
BAL="$(cast balance "$SENDER" --rpc-url "$RPC_URL")"
MIN_XDC_WEI="${MIN_XDC_WEI:-11000000000000000000}"
if python3 -c "import sys; sys.exit(0 if int('$BAL') >= int('$MIN_XDC_WEI') else 1)"; then :; else
  echo "ABORT: sender $SENDER has XDC $BAL wei < required $MIN_XDC_WEI wei (full optimized sequence gas ~10.73 XDC at 13.5 gwei)" >&2
  exit 2
fi
echo "Preflight OK: chain=50 pump_hash=$PUMP_HASH sender=$SENDER xdc_balance=$BAL required=$MIN_XDC_WEI"

if [[ "$MODE" == "broadcast" ]]; then
  PRIV_CHAIN="$(cast chain-id --rpc-url "$PRIVATE_RPC_URL")"
  [[ "$PRIV_CHAIN" == "50" ]] || { echo "ABORT: PRIVATE_RPC_URL chain id $PRIV_CHAIN != 50" >&2; exit 2; }
  echo "LIVE BROADCAST MODE via PRIVATE_RPC_URL (own/validator XDC node); no keys printed."
  forge script script/Execute.s.sol:Execute --rpc-url "$PRIVATE_RPC_URL" --broadcast --slow -vvvv
else
  echo "DRY-RUN MODE: simulating on RPC_URL; no transaction will be broadcast."
  forge script script/Execute.s.sol:Execute --rpc-url "$RPC_URL" -vvvv
fi
