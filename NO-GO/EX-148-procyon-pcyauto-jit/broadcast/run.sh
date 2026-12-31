#!/usr/bin/env bash
# Guarded launcher for EX-148 (Procyon PCYAutoCompound JIT, Cronos chain id 25).
# Default is --dry-run simulation only (PRIVATE_KEY ignored/unset). Verdict is NO-GO:
# expected net < $5 even before bridge/repatriation costs; EOA-only notContract gate.
set -euo pipefail
cd "$(dirname "$0")"

MODE="--dry-run"
if [[ $# -gt 0 ]]; then
  case "$1" in
    --dry-run|--broadcast) MODE="$1"; shift ;;
    *) echo "Usage: $0 [--dry-run|--broadcast]" >&2; exit 2 ;;
  esac
fi

VAULT="0x63A3F0a1DC1944FfA8C8fA7cc1F9fb212ce69E9D"
MC="0x27e85F98B48D447D0148AFeCa7b149b0E69c2c2e"
PAIR_A="0xFa7Eb59bf6c92796d897e6C252BD6a2a862A408b"
PAIR_B="0xf0AE7f424d0ef955C38B613df5cadB2A64288E6A"
EXPECTED_VAULT_HASH="0x9c3516e1633b24f497fe0c99362973c905cec42902d9e6d7c88ec15f9469144f"
EXPECTED_MC_HASH="0x33653fe207cbd275aad63928d522e17bae70cd7671da2e159ce27a51882d83f8"
: "${RPC_URL:?set RPC_URL to a Cronos (chain id 25) RPC endpoint; never embed key-bearing URLs in files}"

chain_id=$(cast chain-id --rpc-url "$RPC_URL")
if [[ "$chain_id" != "25" ]]; then
  echo "ABORT: RPC_URL chain id=$chain_id, expected 25 (Cronos)." >&2
  exit 1
fi
block=$(cast block-number --rpc-url "$RPC_URL")
vh=$(cast keccak "$(cast code "$VAULT" --rpc-url "$RPC_URL")")
mh=$(cast keccak "$(cast code "$MC" --rpc-url "$RPC_URL")")
if [[ "$vh" != "$EXPECTED_VAULT_HASH" || "$mh" != "$EXPECTED_MC_HASH" ]]; then
  echo "ABORT: codehash mismatch vault=$vh mc=$mh." >&2
  exit 1
fi
paused=$(cast call "$VAULT" "paused()(bool)" --rpc-url "$RPC_URL" | awk '{print $1}')
pending=$(cast call "$MC" "pendingPCY(uint256,address)(uint256)" 0 "$VAULT" --rpc-url "$RPC_URL" | awk '{print $1}')
if [[ "$paused" != "false" ]]; then echo "ABORT: vault paused." >&2; exit 1; fi
if [[ "$pending" == "0" ]]; then echo "ABORT: pending PCY is zero." >&2; exit 1; fi
echo "EX-148 preflight"
echo "  chain_id=25 block=$block"
echo "  vault=$VAULT codehash=$vh paused=$paused"
echo "  mc=$MC codehash=$mh pendingPCY=$pending"
echo "  pairA=$PAIR_A pairB=$PAIR_B"
echo '  VERDICT=NO-GO: max net ~0.56 USD before bridge; below 5 USD floor; EOA-only blocks atomic flashloan.'

if [[ "$MODE" == "--dry-run" ]]; then
  if [[ -z "${SENDER:-}" ]]; then
    echo "ABORT: set SENDER to your EOA address for read-only dry-run simulation." >&2
    exit 1
  fi
  echo "  mode=DRY_RUN (PRIVATE_KEY deliberately ignored)"
  env -u PRIVATE_KEY DRY_RUN=true SENDER="$SENDER" \
    forge script script/ProcyonJit.s.sol:ProcyonJit --rpc-url "$RPC_URL" -vvv
  echo "DRY-RUN complete. No transaction signed or broadcast."
  exit 0
fi

[[ "${CONFIRM_BROADCAST:-NO}" == "YES" ]] || { echo "ABORT: set CONFIRM_BROADCAST=YES to broadcast." >&2; exit 1; }
[[ "${ACKNOWLEDGE_NO_GO:-NO}" == "YES_BELOW_5USD_THRESHOLD" ]] || { echo "ABORT: verdict is NO-GO (<\$5). Set ACKNOWLEDGE_NO_GO=YES_BELOW_5USD_THRESHOLD to override (not recommended)." >&2; exit 1; }
: "${PRIVATE_KEY:?set PRIVATE_KEY in env only (never store/echo)}"
BROADCAST_RPC_URL="${BROADCAST_RPC_URL:-https://evm.cronos.org}"
[[ "$(cast chain-id --rpc-url "$BROADCAST_RPC_URL")" == "25" ]] || { echo "ABORT: BROADCAST_RPC_URL not chain 25." >&2; exit 1; }
echo "  mode=BROADCAST (NO-GO acknowledged; ensure SENDER/EOA holds CAPITAL_WEI WCRO)"
DRY_RUN=false forge script script/ProcyonJit.s.sol:ProcyonJit \
  --rpc-url "$BROADCAST_RPC_URL" --broadcast -vvv
