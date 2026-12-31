#!/usr/bin/env bash
# EX-113 Beracana - guarded launcher (Berachain / chain id 80094).
# Default = DRY-RUN (forge simulation, no broadcast).
# Live broadcast requires: --broadcast AND CONFIRM_BROADCAST=YES AND PRIVATE_RPC_URL.
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"
if [[ "${1:-}" == "--broadcast" ]]; then MODE="broadcast"; shift || true; elif [[ "${1:-}" == "--dry-run" ]]; then shift || true; fi
if [[ "$MODE" == "broadcast" ]]; then
  [[ "${CONFIRM_BROADCAST:-}" == "YES" ]] || { echo "ABORT: live broadcast requires CONFIRM_BROADCAST=YES" >&2; exit 2; }
  [[ -n "${PRIVATE_RPC_URL:-}" ]] || { echo "ABORT: live broadcast requires PRIVATE_RPC_URL (own/trusted Berachain RPC; no verified public private-mempool builder relay)" >&2; exit 2; }
fi
[[ -n "${PRIVATE_KEY:-}" ]] || { echo "ABORT: PRIVATE_KEY env var required (never commit it)" >&2; exit 2; }
[[ -n "${RPC_URL:-}" ]] || { echo "ABORT: RPC_URL env var required for preflight/read/simulation" >&2; exit 2; }

CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
[[ "$CHAIN_ID" == "80094" ]] || { echo "ABORT: RPC_URL chain id is $CHAIN_ID, expected 80094 (Berachain)" >&2; exit 2; }

VH="$(cast code 0x9a6125b077f1baf6f7f4936dedc5c2765393b867 --rpc-url "$RPC_URL" | cast keccak)"
[[ "$VH" == "0x24e447292174c762dc674a65358eae443d5d14039bf980c879710b83fb4936e0" ]] || { echo "ABORT: vault bytecode hash changed: $VH" >&2; exit 2; }

SENDER="$(cast wallet address --private-key "$PRIVATE_KEY")"
BAL="$(cast balance "$SENDER" --rpc-url "$RPC_URL")"
MIN_BAL_WEI="${MIN_BALANCE_WEI:-200000000000000000}"
if python3 -c "import sys; sys.exit(0 if int('$BAL') >= int('$MIN_BAL_WEI') else 1)"; then :; else
  echo "ABORT: sender $SENDER has BERA $BAL wei < required $MIN_BAL_WEI wei (0.13 WBERA/round inventory + first-call gas)" >&2
  exit 2
fi
echo "Preflight OK: chain=80094 vault_hash=$VH sender=$SENDER bera_balance=$BAL required=$MIN_BAL_WEI"

if [[ "$MODE" == "broadcast" ]]; then
  PRIV_CHAIN="$(cast chain-id --rpc-url "$PRIVATE_RPC_URL")"
  [[ "$PRIV_CHAIN" == "80094" ]] || { echo "ABORT: PRIVATE_RPC_URL chain id $PRIV_CHAIN != 80094" >&2; exit 2; }
  echo "LIVE BROADCAST MODE via PRIVATE_RPC_URL (own/trusted Berachain RPC); no keys printed."
  forge script script/Execute.s.sol:Execute --rpc-url "$PRIVATE_RPC_URL" --broadcast --slow -vvvv
else
  echo "DRY-RUN MODE: simulating on RPC_URL; no transaction will be broadcast."
  forge script script/Execute.s.sol:Execute --rpc-url "$RPC_URL" -vvvv
fi
