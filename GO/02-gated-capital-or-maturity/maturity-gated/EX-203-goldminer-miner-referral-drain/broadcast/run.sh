#!/usr/bin/env bash
# EX-203 GoldMiner (Sonic chain id 146) guarded Foundry runner.
# DEFAULT IS DRY-RUN/FORK SIMULATION (no --broadcast). Broadcasting requires
# --broadcast AND CONFIRM_BROADCAST=YES AND env keys. No keys/URLs with keys in files.
# Env names: RPC_URL (default keyless public Sonic RPC), PRIVATE_KEY (A, broadcast only),
# REFERRAL_PRIVATE_KEY (B, broadcast only), REFERRAL_ADDRESS (B address; derived if key set),
# OP=simulate|approve|open|referral_sell|hatch|collect, CONFIRM_BROADCAST=YES.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RPC_URL="${PRIVATE_RPC_URL:-${RPC_URL:-https://rpc.soniclabs.com}}"
OP="${OP:-simulate}"

CHAIN=$(cast chain-id --rpc-url "$RPC_URL")
if [[ "$CHAIN" != "146" ]]; then echo "ABORT: chain id $CHAIN != 146 (Sonic)" >&2; exit 3; fi

# --- code/state preflight at current head ---
NATIVE=0x112ab27F55B30619AFc9Db89bEf89990627DeCd5
MINER_A=0x463e7241a203D2e42c39F369BA13F7AE38C5C17c
MINER_B=0xbb140C0698F526d10FC7De31DCc4370E60C83F95
USDC=0x29219dd400f2Bf60E5a23d13Be72B486D4038894
for pair in "$NATIVE:0x676047630689c122a17ecf46df537936d5cc1538b3c49b4428ad63d1fe24d803" "$MINER_A:0x1fc53e595a50e5528111b1573845da14cb813210a6af869561647afde818724a" "$MINER_B:0x1fc53e595a50e5528111b1573845da14cb813210a6af869561647afde818724a"; do
  A="${pair%%:*}"; H="${pair##*:}"
  CH=$(cast code "$A" --rpc-url "$RPC_URL" | cast keccak)
  if [[ "$CH" != "$H" ]]; then echo "ABORT: code hash changed at $A ($CH)" >&2; exit 4; fi
done
BAL_N=$(cast balance "$NATIVE" --rpc-url "$RPC_URL")
BAL_A=$(cast call "$USDC" "balanceOf(address)(uint256)" "$MINER_A" --rpc-url "$RPC_URL" | awk '{print $1}')
BAL_B=$(cast call "$USDC" "balanceOf(address)(uint256)" "$MINER_B" --rpc-url "$RPC_URL" | awk '{print $1}')
GAS_PRICE=$(cast gas-price --rpc-url "$RPC_URL")
echo "preflight: chain=146 nativeS=$BAL_N usdcA=$BAL_A usdcB=$BAL_B gasPriceWei=$GAS_PRICE op=$OP"

BROADCAST=0
for arg in "$@"; do if [[ "$arg" == "--broadcast" ]]; then BROADCAST=1; fi; done

if [[ "$BROADCAST" != "1" ]]; then
  echo "DRY-RUN: no transaction broadcast (default)"
  export RPC_URL OP DRY_RUN=1
  cd "$SCRIPT_DIR"
  exec forge script script/GoldMinerOps.s.sol:GoldMinerOps --rpc-url "$RPC_URL" -vv
fi

# --- explicit broadcast gates ---
if [[ "${CONFIRM_BROADCAST:-}" != "YES" ]]; then echo "ABORT: --broadcast requires CONFIRM_BROADCAST=YES" >&2; exit 7; fi
if [[ -z "${RPC_URL:-}" || "$RPC_URL" == *"dkey="* || "$RPC_URL" == *"apikey="* || "$RPC_URL" == *"/v2/"* ]]; then echo "ABORT: use keyless RPC_URL or PRIVATE_RPC_URL; never commit key-bearing URLs" >&2; exit 7; fi
if [[ "$OP" == "referral_sell" ]]; then
  if [[ -z "${REFERRAL_PRIVATE_KEY:-}" ]]; then echo "ABORT: REFERRAL_PRIVATE_KEY env required for referral_sell" >&2; exit 2; fi
  ADDR=$(cast wallet address --private-key "$REFERRAL_PRIVATE_KEY")
  REFERRAL_ADDRESS="$ADDR" export REFERRAL_ADDRESS
  echo "broadcast signer B=$ADDR"
else
  if [[ -z "${PRIVATE_KEY:-}" ]]; then echo "ABORT: PRIVATE_KEY env required" >&2; exit 2; fi
  ADDR=$(cast wallet address --private-key "$PRIVATE_KEY")
  if [[ -n "${REFERRAL_PRIVATE_KEY:-}" && -z "${REFERRAL_ADDRESS:-}" ]]; then REFERRAL_ADDRESS=$(cast wallet address --private-key "$REFERRAL_PRIVATE_KEY"); export REFERRAL_ADDRESS; fi
  if [[ -z "${REFERRAL_ADDRESS:-}" ]]; then echo "ABORT: REFERRAL_ADDRESS or REFERRAL_PRIVATE_KEY env required (distinct B address)" >&2; exit 2; fi
  REF_ADDR=$(cast to-check-sum-address "$REFERRAL_ADDRESS")
  if [[ "$REF_ADDR" == "$ADDR" ]]; then echo "ABORT: referral B must be distinct from A" >&2; exit 2; fi
  echo "broadcast signer A=$ADDR referral=$REF_ADDR"
  if [[ "$OP" == "open" ]]; then
    if [[ "$BAL_N" != "3825486287321771063" || "$BAL_A" != "8398868" || "$BAL_B" != "550768" ]]; then echo "ABORT: pool state changed since pin 84578222 (already exploited or drained)" >&2; exit 5; fi
    USDC_BAL=$(cast call "$USDC" "balanceOf(address)(uint256)" "$ADDR" --rpc-url "$RPC_URL" | awk '{print $1}')
    S_BAL=$(cast balance "$ADDR" --rpc-url "$RPC_URL")
    if (( USDC_BAL < 142917 )); then echo "ABORT: A USDC balance $USDC_BAL < 142917 required for deposits" >&2; exit 6; fi
    if (( S_BAL < 61207780597148337 )); then echo "ABORT: A S balance $S_BAL < 0.0612078 S deposit" >&2; exit 6; fi
  fi
fi
export RPC_URL OP DRY_RUN=0
cd "$SCRIPT_DIR"
exec forge script script/GoldMinerOps.s.sol:GoldMinerOps --rpc-url "$RPC_URL" --broadcast --slow -vvvv
