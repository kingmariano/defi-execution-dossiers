#!/usr/bin/env bash
set -euo pipefail

# EX-239 guarded runner (BSC chain 56 or Polygon chain 137). Default is DRY-RUN.
# Usage: ./run.sh [status|--dry-run|--broadcast]
# Env:
#   RPC_URL              required BSC or Polygon RPC (chain id 56 or 137), status/dry-run
#   AMOUNT_OUT           optional raw output amount (default 1000e18 USDT BSC / 1000e6 USDC Polygon)
#   PRIVATE_KEY          only for --broadcast (read from env only; never in files)
#   PRIVATE_RPC_URL      only for --broadcast (private/sequencer/own-node route, same chain)
#   CONFIRM_BROADCAST    must equal YES_I_UNDERSTAND for --broadcast
#   ACKNOWLEDGE_NO_GO    must equal YES_I_UNDERSTAND_FEE_ONLY_0_USD_PROFIT for --broadcast
# No key or key-bearing URL is stored in this package; never echo keys.

MODE="${1:---dry-run}"
HERE="$(cd "$(dirname "$0")" && pwd)"
FEE_EXEMPT="0x1EF0573871C5E074C7b17cB562A40576987A867F"

usage() {
  cat <<EOF
Usage: $0 [status|--dry-run|--broadcast]
Default: --dry-run (no key, no broadcast).
Env: RPC_URL (required), AMOUNT_OUT (optional).
     --broadcast additionally requires PRIVATE_KEY + PRIVATE_RPC_URL +
     CONFIRM_BROADCAST=YES_I_UNDERSTAND + ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_FEE_ONLY_0_USD_PROFIT.
VERDICT: NO-GO (fee saving on caller's own swap only; $0 net profit; max $0.50 saving at $500 budget).
EOF
}

if [[ "${MODE}" == "--help" || "${MODE}" == "-h" ]]; then usage; exit 0; fi
if [[ -z "${RPC_URL:-}" ]]; then echo "ABORT: RPC_URL env not set" >&2; exit 2; fi
RPC_CHAIN="$(cast chain-id --rpc-url "$RPC_URL")"

case "$RPC_CHAIN" in
  56)
    OLD_CORE="0x22E51c8090086502227a66D2A2E1335D7A5B1aEC"
    NEW_CORE="0xf877372F3FA2a8D150F72C389347c5A76B7d2aE9"
    TOKEN_IN="0xbb4CdB9CBd36B01bD1cBaEBF2De08d9173bc095c"
    TOKEN_OUT="0x55d398326f99059fF775485246999027B3197955"
    EXPECTED_CODEHASH="0x4ebae7144ccddd2a37efdd8bb6fa8e0d956af1577e0d80b8366391170d2b9046"
    DEFAULT_OUT="1000000000000000000000"
    ;;
  137)
    OLD_CORE="0xc1409502815C4274e2e4F0c5EE3a32d0ce76f2c9"
    NEW_CORE="0xCfd2d5F8A01A30cfc63A8F9Bf71f48e11a88Ebc3"
    TOKEN_IN="0x0d500B1d8E8eF31E21C99d1Db9A6444d3ADf1270"
    TOKEN_OUT="0x3c499c542cEF5E3811e1192ce70d8cC03d5c3359"
    EXPECTED_CODEHASH="0x9d91958b9de2d8f9c4350df00d2b1673995bde80f4d4d4ec0a303b293cfea0b4"
    DEFAULT_OUT="1000000000"
    ;;
  *)
    echo "ABORT: RPC_URL chain id $RPC_CHAIN not supported (expected 56 BSC or 137 Polygon)" >&2
    exit 3
    ;;
esac
AMOUNT_OUT="${AMOUNT_OUT:-$DEFAULT_OUT}"

preflight() {
  local codehash fee_bps aff block treasury
  block="$(cast block-number --rpc-url "$RPC_URL")"
  codehash="$(cast codehash "$OLD_CORE" --rpc-url "$RPC_URL")"
  if [[ "$codehash" != "$EXPECTED_CODEHASH" ]]; then
    echo "ABORT: old core codehash $codehash != $EXPECTED_CODEHASH (upgraded/fixed?)" >&2; exit 4
  fi
  fee_bps="$(cast call "$OLD_CORE" 'treasuryFeeBps()(uint16)' --rpc-url "$RPC_URL" | awk '{print $1}')"
  if [[ "$fee_bps" != "10" ]]; then echo "ABORT: treasuryFeeBps=$fee_bps != 10" >&2; exit 5; fi
  mapfile -t aff < <(cast call "$OLD_CORE" 'affiliates(address)(uint16,uint16,bool)' "$FEE_EXEMPT" --rpc-url "$RPC_URL" | awk '{print $1}')
  if [[ "${aff[0]:-}" != "0" || "${aff[1]:-}" != "0" || "${aff[2]:-}" != "true" ]]; then
    echo "ABORT: fee-exempt affiliate state changed: ${aff[*]:-empty}" >&2; exit 6
  fi
  treasury="$(cast call "$OLD_CORE" 'treasuryAddress()(address)' --rpc-url "$RPC_URL" | awk '{print $1}')"
  echo "EX-239 preflight (NO-GO): chain=$RPC_CHAIN block=$block old_core=$OLD_CORE new_core=$NEW_CORE"
  echo "  codehash=$codehash treasuryFeeBps=$fee_bps treasury=$treasury fee_exempt=$FEE_EXEMPT affiliates=(0,0,true)"
  echo "  tokenIn=$TOKEN_IN tokenOut=$TOKEN_OUT AMOUNT_OUT=$AMOUNT_OUT (raw units)"
  if [[ "$RPC_CHAIN" == "56" ]]; then
    echo "  live fee saving at 1000 USDT exact-out = 0.002192072635595707 WBNB (~\$0.999); 500 USD budget cap ~\$0.50"
  else
    echo "  live fee saving at 1000 USDC exact-out = 18.766221139587693688 WPOL (~\$1.015); 500 USD budget cap ~\$0.50"
  fi
}

if [[ "${MODE}" == "status" ]]; then preflight; echo "status only; no tx built or broadcast"; exit 0; fi
if [[ "${MODE}" != "--dry-run" && "${MODE}" != "--broadcast" ]]; then usage; exit 2; fi
preflight

if [[ "${MODE}" == "--dry-run" ]]; then
  if [[ -n "${PRIVATE_KEY:-}" ]]; then
    echo "ABORT: unset PRIVATE_KEY for --dry-run (script refuses to read a key in dry-run)" >&2; exit 7
  fi
  echo "DRY-RUN local fork simulation only (no broadcast)."
  ( cd "$HERE" && env -u PRIVATE_KEY DRY_RUN=1 AMOUNT_OUT="$AMOUNT_OUT" forge script script/Exec239.s.sol --rpc-url "$RPC_URL" -vvvv )
  exit 0
fi

# --broadcast path: double-gated, explicitly discouraged (NO-GO).
if [[ "${CONFIRM_BROADCAST:-}" != "YES_I_UNDERSTAND" ]]; then echo "ABORT: --broadcast requires CONFIRM_BROADCAST=YES_I_UNDERSTAND" >&2; exit 8; fi
if [[ "${ACKNOWLEDGE_NO_GO:-}" != "YES_I_UNDERSTAND_FEE_ONLY_0_USD_PROFIT" ]]; then echo "ABORT: --broadcast requires ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_FEE_ONLY_0_USD_PROFIT" >&2; exit 9; fi
if [[ -z "${PRIVATE_KEY:-}" ]]; then echo "ABORT: --broadcast requires PRIVATE_KEY env" >&2; exit 10; fi
if [[ -z "${PRIVATE_RPC_URL:-}" ]]; then echo "ABORT: --broadcast requires PRIVATE_RPC_URL (private/sequencer/own-node route)" >&2; exit 11; fi
PRIV_CHAIN="$(cast chain-id --rpc-url "$PRIVATE_RPC_URL")"
if [[ "$PRIV_CHAIN" != "$RPC_CHAIN" ]]; then echo "ABORT: PRIVATE_RPC_URL chain id $PRIV_CHAIN != $RPC_CHAIN" >&2; exit 3; fi
SENDER="$(cast wallet address --private-key "$PRIVATE_KEY")"
echo "BROADCASTING EX-239 from $SENDER via private RPC (NO-GO acknowledged; this only discounts your own swap)."
( cd "$HERE" && DRY_RUN=0 AMOUNT_OUT="$AMOUNT_OUT" forge script script/Exec239.s.sol --rpc-url "$PRIVATE_RPC_URL" --broadcast -vv )
