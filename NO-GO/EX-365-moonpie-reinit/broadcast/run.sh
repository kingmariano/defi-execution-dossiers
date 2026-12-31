#!/usr/bin/env bash
set -euo pipefail
# EX-365 MoonPie (Asset Chain, chain id 42420) guarded runner. VERDICT: NO-GO (net ~$0.0101 on Asset Chain, far below $5).
MODE="${1:---dry-run}"
HERE="$(cd "$(dirname "$0")" && pwd)"
XRWA="0x02afe9989D86a0357fbb238579FE035dc17BcAB0"
V2_1="0x752B21A8280c121f52089B92a5c026775722d08b"
V2_2="0x95171D12D8271c67a2870F8d8ebf6EAD3Ab089fD"
ORACLE="0x67dFd90607711e98475e70f8B1B30A569d28D5Dc"
CHAIN_ID="42420"
EXPECTED_XRWA_CODEHASH="0xb1eacea0660f0299f5d475fc716d0fc32f8dc57aa0bc3dc688f82fc505de2f36"
EXPECTED_V2_IMPL="0xe4190ecfa200706767898629f2266a6fc29735759e57c9eb19fe9ed7bbec0686"
EXPECTED_V2_BAL1="1682685485759220"
EXPECTED_V2_BAL2="105944545296762"
EXPECTED_PRE_BALANCE="15785169968944018"

usage(){ cat <<U
Usage: $0 [status|--dry-run|--broadcast]
Default --dry-run (local fork; PRIVATE_KEY must be unset).
Env for status/dry-run: RPC_URL (Asset Chain, chain id 42420).
Env for --broadcast (discouraged NO-GO): PRIVATE_KEY, PRIVATE_RPC_URL, CONFIRM_BROADCAST=YES_I_UNDERSTAND, ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_NET_0_01_USD.
U
}
if [[ "${MODE}" == "-h" || "${MODE}" == "--help" ]]; then usage; exit 0; fi
if [[ -z "${RPC_URL:-}" ]]; then echo "ABORT: RPC_URL env not set" >&2; exit 2; fi
if [[ "$(cast chain-id --rpc-url "$RPC_URL")" != "$CHAIN_ID" ]]; then echo "ABORT: RPC_URL not chain 42420" >&2; exit 3; fi
preflight(){
  local block
  block="$(cast block-number --rpc-url "$RPC_URL")"
  [[ "$(cast codehash "$XRWA" --rpc-url "$RPC_URL")" == "$EXPECTED_XRWA_CODEHASH" ]] || { echo "ABORT: xRWA codehash changed" >&2; exit 4; }
  [[ "$(cast codehash 0xcF31fe9Fd2FaB5Dc0cC20Fa8BD5f616038B0E5c3 --rpc-url "$RPC_URL")" == "$EXPECTED_V2_IMPL" ]] || { echo "ABORT: V2 exchange impl codehash changed" >&2; exit 5; }
  local b1 b2 price
  b1="$(cast call "$XRWA" 'balanceOf(address)(uint256)' "$V2_1" --rpc-url "$RPC_URL" | awk '{print $1}')"
  b2="$(cast call "$XRWA" 'balanceOf(address)(uint256)' "$V2_2" --rpc-url "$RPC_URL" | awk '{print $1}')"
  price="$(cast call "$ORACLE" 'getLatestPrice()(uint256,uint256)' --rpc-url "$RPC_URL" | head -1 | awk '{print $1}')"
  echo "EX-365 preflight (NO-GO): chain=42420 block=$block xRWA_price=$price V2_1_xRWA=$b1 V2_2_xRWA=$b2"
  [[ "$b1" == "$EXPECTED_V2_BAL1" ]] || { echo "ABORT: V2 clone1 balance changed" >&2; exit 6; }
  [[ "$b2" == "$EXPECTED_V2_BAL2" ]] || { echo "ABORT: V2 clone2 balance changed" >&2; exit 7; }
}
if [[ "${MODE}" == "status" ]]; then preflight; echo "status only; no tx built or broadcast. Net on Asset Chain ~0.0101 USD; bridge to ETH uneconomic."; exit 0; fi
if [[ "${MODE}" != "--dry-run" && "${MODE}" != "--broadcast" ]]; then usage; exit 2; fi
preflight
if [[ "${MODE}" == "--dry-run" ]]; then
  if [[ -n "${PRIVATE_KEY:-}" ]]; then echo "ABORT: unset PRIVATE_KEY for --dry-run" >&2; exit 9; fi
  echo "DRY-RUN local fork simulation only (no broadcast)."
  ( cd "$HERE" && DRY_RUN=1 forge script script/MoonpieSweep.s.sol:EX365MoonpieSweep --rpc-url "$RPC_URL" -vvvv )
  exit 0
fi
[[ "${CONFIRM_BROADCAST:-}" == "YES_I_UNDERSTAND" ]] || { echo "ABORT: --broadcast requires CONFIRM_BROADCAST=YES_I_UNDERSTAND" >&2; exit 10; }
[[ "${ACKNOWLEDGE_NO_GO:-}" == "YES_I_UNDERSTAND_NET_0_01_USD" ]] || { echo "ABORT: --broadcast requires ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_NET_0_01_USD" >&2; exit 11; }
[[ -n "${PRIVATE_KEY:-}" ]] || { echo "ABORT: --broadcast requires PRIVATE_KEY env" >&2; exit 12; }
[[ -n "${PRIVATE_RPC_URL:-}" ]] || { echo "ABORT: --broadcast requires PRIVATE_RPC_URL (private Asset Chain route)" >&2; exit 13; }
[[ "$(cast chain-id --rpc-url "$PRIVATE_RPC_URL")" == "$CHAIN_ID" ]] || { echo "ABORT: PRIVATE_RPC_URL not chain 42420" >&2; exit 3; }
SENDER="$(cast wallet address --private-key "$PRIVATE_KEY")"
XBAL="$(cast call "$XRWA" 'balanceOf(address)(uint256)' "$SENDER" --rpc-url "$PRIVATE_RPC_URL" | awk '{print $1}')"
NBAL="$(cast balance "$SENDER" --rpc-url "$PRIVATE_RPC_URL")"
[[ "$XBAL" -ge "$EXPECTED_PRE_BALANCE" ]] || { echo "ABORT: sender xRWA balance $XBAL < required $EXPECTED_PRE_BALANCE" >&2; exit 14; }
[[ "$NBAL" -ge 30000000000000000 ]] || { echo "ABORT: sender native RWA balance $NBAL < 0.03 RWA for gas" >&2; exit 15; }
echo "BROADCASTING EX-365 from $SENDER via private RPC (NO-GO acknowledged)."
( cd "$HERE" && DRY_RUN=0 forge script script/MoonpieSweep.s.sol:EX365MoonpieSweep --rpc-url "$PRIVATE_RPC_URL" --broadcast -vv )
