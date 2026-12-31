#!/usr/bin/env bash
set -euo pipefail
# EX-364 Mint Club V1 (BSC) guarded runner. VERDICT: NO-GO (net on BSC ~$0.033; far below $5).
# Default mode is --dry-run (local fork simulation, no key). Usage: ./run.sh [status|--dry-run|--broadcast]
MODE="${1:---dry-run}"
HERE="$(cd "$(dirname "$0")" && pwd)"
BOND="0x8BBac0C7583Cc146244a18863E708bFFbbF19975"
ZAPV2="0x5d1f0031eC952761294D6326A41f123AE7785546"
ZAPV5="0x35A358F72024ac7ca040CAAE314296E5377E6157"
BUIDLER="0x5b46362b26B97c7acC40e5FFF67B502B4f247653"
ECW="0xD5612b54A7Ce0e463fc394692c55858b1fDE6F18"
CHAIN_ID="56"
EXPECTED_BOND_CODEHASH="0x946bc06cd45f7cfeb985602544793893d6f107e156b9e085c6c4c8c3a8e79efb"
EXPECTED_ZAPV2_CODEHASH="0xd7e4d5d562a94b6ae8ca9c1e255fe194ca3c3097fb7177a02cb942c3605f5708"
EXPECTED_ZAPV5_CODEHASH="0x4ca8d991732242cc252ada7369a5ded7e5c64b76d3769ed4c2f17975908294d0"
EXPECTED_BUIDLER="550000000000000000000"
EXPECTED_ECW="250000000000000000000"

usage(){ cat <<U
Usage: $0 [status|--dry-run|--broadcast]
Default --dry-run (local fork; PRIVATE_KEY must be unset).
Env for status/dry-run: RPC_URL (BSC chain id 56).
Env for --broadcast (discouraged NO-GO): PRIVATE_KEY, PRIVATE_RPC_URL, CONFIRM_BROADCAST=YES_I_UNDERSTAND, ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_NET_0_031_USD.
U
}
if [[ "${MODE}" == "-h" || "${MODE}" == "--help" ]]; then usage; exit 0; fi
if [[ -z "${RPC_URL:-}" ]]; then echo "ABORT: RPC_URL env not set" >&2; exit 2; fi
if [[ "$(cast chain-id --rpc-url "$RPC_URL")" != "$CHAIN_ID" ]]; then echo "ABORT: RPC_URL not chain 56" >&2; exit 3; fi
preflight(){
  local block
  block="$(cast block-number --rpc-url "$RPC_URL")"
  [[ "$(cast codehash "$BOND" --rpc-url "$RPC_URL")" == "$EXPECTED_BOND_CODEHASH" ]] || { echo "ABORT: Bond codehash changed/fixed" >&2; exit 4; }
  [[ "$(cast codehash "$ZAPV2" --rpc-url "$RPC_URL")" == "$EXPECTED_ZAPV2_CODEHASH" ]] || { echo "ABORT: ZapV2 codehash changed/fixed" >&2; exit 5; }
  [[ "$(cast codehash "$ZAPV5" --rpc-url "$RPC_URL")" == "$EXPECTED_ZAPV5_CODEHASH" ]] || { echo "ABORT: ZapV5 codehash changed/fixed" >&2; exit 6; }
  local b e
  b="$(cast call "$BUIDLER" 'balanceOf(address)(uint256)' "$ZAPV2" --rpc-url "$RPC_URL" | awk '{print $1}')"
  e="$(cast call "$ECW" 'balanceOf(address)(uint256)' "$ZAPV5" --rpc-url "$RPC_URL" | awk '{print $1}')"
  echo "EX-364 preflight (NO-GO): chain=56 block=$block ZapV2_BUIDLER=$b ZapV5_ECW=$e"
  [[ "$b" == "$EXPECTED_BUIDLER" ]] || { echo "ABORT: ZapV2 BUIDLER changed (expected $EXPECTED_BUIDLER); re-derive" >&2; exit 7; }
  [[ "$e" == "$EXPECTED_ECW" ]] || { echo "ABORT: ZapV5 ECW changed (expected $EXPECTED_ECW); re-derive" >&2; exit 8; }
}
if [[ "${MODE}" == "status" ]]; then preflight; echo "status only; no tx built or broadcast. On-chain net ~0.0314 USD; bridge round-trip > profit."; exit 0; fi
if [[ "${MODE}" != "--dry-run" && "${MODE}" != "--broadcast" ]]; then usage; exit 2; fi
preflight
if [[ "${MODE}" == "--dry-run" ]]; then
  if [[ -n "${PRIVATE_KEY:-}" ]]; then echo "ABORT: unset PRIVATE_KEY for --dry-run" >&2; exit 9; fi
  echo "DRY-RUN local fork simulation only (no broadcast)."
  ( cd "$HERE" && DRY_RUN=1 forge script script/Sweep.s.sol:EX364MintClubSweep --rpc-url "$RPC_URL" -vvvv )
  exit 0
fi
[[ "${CONFIRM_BROADCAST:-}" == "YES_I_UNDERSTAND" ]] || { echo "ABORT: --broadcast requires CONFIRM_BROADCAST=YES_I_UNDERSTAND" >&2; exit 10; }
[[ "${ACKNOWLEDGE_NO_GO:-}" == "YES_I_UNDERSTAND_NET_0_031_USD" ]] || { echo "ABORT: --broadcast requires ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_NET_0_031_USD" >&2; exit 11; }
[[ -n "${PRIVATE_KEY:-}" ]] || { echo "ABORT: --broadcast requires PRIVATE_KEY env" >&2; exit 12; }
[[ -n "${PRIVATE_RPC_URL:-}" ]] || { echo "ABORT: --broadcast requires PRIVATE_RPC_URL (private BSC route)" >&2; exit 13; }
[[ "$(cast chain-id --rpc-url "$PRIVATE_RPC_URL")" == "$CHAIN_ID" ]] || { echo "ABORT: PRIVATE_RPC_URL not chain 56" >&2; exit 3; }
SENDER="$(cast wallet address --private-key "$PRIVATE_KEY")"
BAL="$(cast balance "$SENDER" --rpc-url "$PRIVATE_RPC_URL")"
if [[ "$BAL" -lt 100000000000000 ]] 2>/dev/null; then echo "ABORT: sender BNB balance < 0.0001 BNB needed for swap+gas" >&2; exit 14; fi
echo "BROADCASTING EX-364 from $SENDER via private RPC (NO-GO acknowledged)."
( cd "$HERE" && DRY_RUN=0 forge script script/Sweep.s.sol:EX364MintClubSweep --rpc-url "$PRIVATE_RPC_URL" --broadcast -vv )
