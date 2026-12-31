#!/usr/bin/env bash
set -euo pipefail

# EX-336 guarded Lens Chain runner. Default mode is DRY-RUN (RPC-native simulation; no key required).
# Usage: ./run.sh [status|--dry-run|--broadcast]
# Env:
#   RPC_URL              required Lens Chain RPC (chain id 232), used for status and dry-run
#   PRIVATE_KEY          only for --broadcast (never for dry-run; read from env only)
#   PRIVATE_RPC_URL      only for --broadcast (private/own/operator RPC, chain id 232)
#   CONFIRM_BROADCAST    must equal YES_I_UNDERSTAND for --broadcast
#   ACKNOWLEDGE_NO_GO    must equal YES_I_UNDERSTAND_NET_0_03_USD for --broadcast
# No key or key-bearing URL is stored in this package; never echo keys.

MODE="${1:---dry-run}"
HERE="$(cd "$(dirname "$0")" && pwd)"
HELPER="0x1cCf0A481e3824E271C4b89a79E00c838D4A465B"
IMPL_SLOT="0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc"
EXPECTED_IMPL="0xf14155b9f77e2302a8a849038b94891f98909c7b"
EXPECTED_CODEHASH="0xe2ac9a36a68378a8554c4f33cb15a04358a2a5c8fdfff0538059521137e6406d"
EXPECTED_BALANCE="30000000000000000"
CHAIN_ID="232"

usage() {
  cat <<'USAGE'
Usage: ./run.sh [status|--dry-run|--broadcast]
Default: --dry-run (RPC eth_call simulation; no key, no broadcast).
Env: RPC_URL (required), PRIVATE_KEY + PRIVATE_RPC_URL + CONFIRM_BROADCAST=YES_I_UNDERSTAND
     + ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_NET_0_03_USD (--broadcast only).
VERDICT: NO-GO (on-chain net ~$0.0294 < $5; ETH bridge/turnaround costs exceed gross). Do not broadcast.
USAGE
}

if [[ "${MODE}" == "--help" || "${MODE}" == "-h" ]]; then usage; exit 0; fi
if [[ -z "${RPC_URL:-}" ]]; then echo "ABORT: RPC_URL env not set" >&2; exit 2; fi
RPC_CHAIN="$(cast chain-id --rpc-url "$RPC_URL")"
if [[ "$RPC_CHAIN" != "$CHAIN_ID" ]]; then echo "ABORT: RPC_URL chain id $RPC_CHAIN != $CHAIN_ID" >&2; exit 3; fi

preflight() {
  local codehash impl bal block
  block="$(cast block-number --rpc-url "$RPC_URL")"
  codehash="$(cast keccak "$(cast code "$HELPER" --rpc-url "$RPC_URL")")"
  if [[ "${codehash,,}" != "$EXPECTED_CODEHASH" ]]; then
    echo "ABORT: helper proxy codehash $codehash != $EXPECTED_CODEHASH" >&2; exit 4
  fi
  impl="0x$(cast storage "$HELPER" "$IMPL_SLOT" --rpc-url "$RPC_URL" | tail -c 41)"
  if [[ "${impl,,}" != "$EXPECTED_IMPL" ]]; then
    echo "ABORT: helper implementation $impl != $EXPECTED_IMPL (upgraded?)" >&2; exit 5
  fi
  bal="$(cast balance "$HELPER" --rpc-url "$RPC_URL")"
  if [[ "$bal" != "$EXPECTED_BALANCE" ]]; then
    echo "ABORT: helper balance $bal != pinned $EXPECTED_BALANCE wei (state changed; re-derive)" >&2; exit 6
  fi
  echo "EX-336 preflight (NO-GO): chain=232 block=$block helper=$HELPER"
  echo "  codehash=$codehash impl=$impl balance=$bal wei (0.03 GHO)"
}

if [[ "${MODE}" == "status" ]]; then preflight; echo "status only; no tx built or broadcast"; exit 0; fi
if [[ "${MODE}" != "--dry-run" && "${MODE}" != "--broadcast" ]]; then usage; exit 2; fi
preflight

if [[ "${MODE}" == "--dry-run" ]]; then
  if [[ -n "${PRIVATE_KEY:-}" ]]; then
    echo "ABORT: unset PRIVATE_KEY for --dry-run (script refuses to read a key in dry-run)" >&2; exit 7
  fi
  echo "DRY-RUN RPC-native simulation only (no key, no broadcast; Lens is zkEVM so plain forge/revm cannot execute its bytecode):"
  echo -n "  eth_call refundNative(0x1111...) from 0xBEEF => "
  cast call "$HELPER" "refundNative(address)" 0x1111111111111111111111111111111111111111 \
    --from 0x000000000000000000000000000000000000bEEF --rpc-url "$RPC_URL"
  echo -n "  eth_call refundNative(0xBEEF) (fresh/non-existing recipient) => "
  if cast call "$HELPER" "refundNative(address)" 0x000000000000000000000000000000000000bEEF \
      --from 0x000000000000000000000000000000000000bEEF --rpc-url "$RPC_URL" >/dev/null 2>&1; then
    echo "unexpected success"
  else
    echo "reverts (expected FailedToTransferNative 0x5a4ddf18)"
  fi
  echo "  eth_estimateGas(from existing EOA 0xf129...) => $(cast estimate "$HELPER" "refundNative(address)" 0x1111111111111111111111111111111111111111 --from 0xf129e522Edf091d6D66f28429aF41A8F030aaD4c --rpc-url "$RPC_URL") gas"
  echo "  gas price => $(cast gas-price --rpc-url "$RPC_URL") wei"
  echo "  expected payout => 0.03 GHO (~\$0.029964); upper-bound gas fee => 0.000538 GHO (~\$0.000538); net => ~\$0.02943 < \$5"
  exit 0
fi

# --broadcast path: double-gated, explicitly discouraged (NO-GO).
if [[ "${CONFIRM_BROADCAST:-}" != "YES_I_UNDERSTAND" ]]; then echo "ABORT: --broadcast requires CONFIRM_BROADCAST=YES_I_UNDERSTAND" >&2; exit 8; fi
if [[ "${ACKNOWLEDGE_NO_GO:-}" != "YES_I_UNDERSTAND_NET_0_03_USD" ]]; then echo "ABORT: --broadcast requires ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_NET_0_03_USD" >&2; exit 9; fi
if [[ -z "${PRIVATE_KEY:-}" ]]; then echo "ABORT: --broadcast requires PRIVATE_KEY env" >&2; exit 10; fi
if [[ -z "${PRIVATE_RPC_URL:-}" ]]; then echo "ABORT: --broadcast requires PRIVATE_RPC_URL (own/private Lens RPC)" >&2; exit 11; fi
PRIV_CHAIN="$(cast chain-id --rpc-url "$PRIVATE_RPC_URL")"
if [[ "$PRIV_CHAIN" != "$CHAIN_ID" ]]; then echo "ABORT: PRIVATE_RPC_URL chain id $PRIV_CHAIN != $CHAIN_ID" >&2; exit 3; fi
SENDER="$(cast wallet address --private-key "$PRIVATE_KEY")"
echo "BROADCASTING EX-336 from $SENDER via private RPC (NO-GO acknowledged)."
echo "  Preflight sender GHO balance (wei): $(cast balance "$SENDER" --rpc-url "$PRIVATE_RPC_URL")"
echo "  Live eth_call check: $(cast call "$HELPER" "refundNative(address)" "$SENDER" --from "$SENDER" --rpc-url "$PRIVATE_RPC_URL")"
( cd "$HERE" && RPC_URL="$PRIVATE_RPC_URL" DRY_RUN=0 forge script script/Sweep.s.sol --rpc-url "$PRIVATE_RPC_URL" --broadcast --skip-simulation --legacy --gas-limit 250000 --gas-price "$(cast gas-price --rpc-url "$PRIVATE_RPC_URL")" -vv )
