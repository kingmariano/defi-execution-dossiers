#!/usr/bin/env bash
set -euo pipefail

# EX-238 guarded BSC runner. Default mode is DRY-RUN (local fork simulation; no key required).
# Usage: ./run.sh [status|--dry-run|--broadcast]
# Env:
#   RPC_URL              required BSC mainnet RPC (chain id 56), used for status and dry-run
#   PRIVATE_KEY          only for --broadcast (never for dry-run; read from env only)
#   PRIVATE_RPC_URL      only for --broadcast (private/validator route, chain id 56)
#   CONFIRM_BROADCAST    must equal YES_I_UNDERSTAND for --broadcast
#   ACKNOWLEDGE_NO_GO    must equal YES_I_UNDERSTAND_NET_0_21_USD for --broadcast
# No key or key-bearing URL is stored in this package; never echo keys.

MODE="${1:---dry-run}"
HERE="$(cd "$(dirname "$0")" && pwd)"
RP12="0xB36599414542F6630d411485d968f25592cA9091"
WBNB="0xbb4CdB9CBd36B01bD1cBaEBF2De08d9173bc095c"
SLOT="0x12e29a131c0bbcca3a0d6d133cfeb10f0eb15a8f78a0480fcf3c2fe363eeb04f"
EXPECTED_CODEHASH="0xfd8f99600f5116c93bb79d5f766d30168f25aa396798519f596a23119558e977"
EXPECTED_GAP="487740640610310"
CHAIN_ID="56"

usage() {
  cat <<EOF
Usage: $0 [status|--dry-run|--broadcast]
Default: --dry-run (no key, no broadcast).
Env: RPC_URL (required), PRIVATE_KEY + PRIVATE_RPC_URL + CONFIRM_BROADCAST=YES_I_UNDERSTAND
     + ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_NET_0_21_USD (--broadcast only).
VERDICT: NO-GO (net on BSC ~\$0.21; after ETH bridge negative). Do not broadcast.
EOF
}

if [[ "${MODE}" == "--help" || "${MODE}" == "-h" ]]; then usage; exit 0; fi
if [[ -z "${RPC_URL:-}" ]]; then echo "ABORT: RPC_URL env not set" >&2; exit 2; fi
RPC_CHAIN="$(cast chain-id --rpc-url "$RPC_URL")"
if [[ "$RPC_CHAIN" != "$CHAIN_ID" ]]; then echo "ABORT: RPC_URL chain id $RPC_CHAIN != $CHAIN_ID" >&2; exit 3; fi

preflight() {
  local codehash bal reserve gap block
  block="$(cast block-number --rpc-url "$RPC_URL")"
  codehash="$(cast codehash "$RP12" --rpc-url "$RPC_URL")"
  if [[ "$codehash" != "$EXPECTED_CODEHASH" ]]; then
    echo "ABORT: RP12 codehash $codehash != $EXPECTED_CODEHASH (upgraded/fixed?)" >&2; exit 4
  fi
  bal="$(cast call "$WBNB" 'balanceOf(address)(uint256)' "$RP12" --rpc-url "$RPC_URL" | awk '{print $1}')"
  reserve_hex="$(cast storage "$RP12" "$SLOT" --rpc-url "$RPC_URL")"
  reserve="$((reserve_hex))"
  if (( bal <= reserve )); then echo "ABORT: no WBNB gap (bal=$bal reserve=$reserve)" >&2; exit 5; fi
  gap=$((bal - reserve))
  echo "EX-238 preflight (NO-GO): chain=56 block=$block RP12=$RP12 codehash=$codehash"
  echo "  WBNB_balance=$bal WBNB_reserve=$reserve gap=$gap wei"
  if [[ "$gap" != "$EXPECTED_GAP" ]]; then
    echo "ABORT: gap $gap != pinned expected $EXPECTED_GAP (state changed; re-derive economics before proceeding)" >&2; exit 6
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
  ( cd "$HERE" && DRY_RUN=1 forge script script/Exploit.s.sol --rpc-url "$RPC_URL" -vvvv )
  exit 0
fi

# --broadcast path: double-gated, explicitly discouraged (NO-GO).
if [[ "${CONFIRM_BROADCAST:-}" != "YES_I_UNDERSTAND" ]]; then echo "ABORT: --broadcast requires CONFIRM_BROADCAST=YES_I_UNDERSTAND" >&2; exit 8; fi
if [[ "${ACKNOWLEDGE_NO_GO:-}" != "YES_I_UNDERSTAND_NET_0_21_USD" ]]; then echo "ABORT: --broadcast requires ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_NET_0_21_USD" >&2; exit 9; fi
if [[ -z "${PRIVATE_KEY:-}" ]]; then echo "ABORT: --broadcast requires PRIVATE_KEY env" >&2; exit 10; fi
if [[ -z "${PRIVATE_RPC_URL:-}" ]]; then echo "ABORT: --broadcast requires PRIVATE_RPC_URL (private/validator route)" >&2; exit 11; fi
PRIV_CHAIN="$(cast chain-id --rpc-url "$PRIVATE_RPC_URL")"
if [[ "$PRIV_CHAIN" != "$CHAIN_ID" ]]; then echo "ABORT: PRIVATE_RPC_URL chain id $PRIV_CHAIN != $CHAIN_ID" >&2; exit 3; fi
SENDER="$(cast wallet address --private-key "$PRIVATE_KEY")"
echo "BROADCASTING EX-238 from $SENDER via private RPC (NO-GO acknowledged)."
( cd "$HERE" && DRY_RUN=0 forge script script/Exploit.s.sol --rpc-url "$PRIVATE_RPC_URL" --broadcast -vv )
