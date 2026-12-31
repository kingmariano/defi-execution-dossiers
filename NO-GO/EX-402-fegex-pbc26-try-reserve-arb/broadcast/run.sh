#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

RPC_URL="${RPC_URL:-https://bsc-rpc.publicnode.com}"
export RPC_URL
POOL="0xbc26Fac021Ee15dEE618c5B67c17a2Fc6eFA430D"
TRY="0xc12eCeE46ed65D970EE5C899FCC7AE133AfF9b03"
fBNB="0x87b1AccE6a1958E522233A737313C086551a5c76"
CONFIRM="YES_I_UNDERSTAND_EX402_NO_GO"
INPUT_WEI="${INPUT_WEI:-150000000000000}"

echo "== EX-402 Fegex P_bc26 TRY reserve arb demo (NO-GO; dry-run default) =="
CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
if [[ "$CHAIN_ID" != "56" ]]; then echo "ABORT: chain id $CHAIN_ID != 56"; exit 1; fi

CODE="$(cast code "$POOL" --rpc-url "$RPC_URL")"
CODE_SIZE=$(( (${#CODE} - 2) / 2 ))
if [[ "$CODE_SIZE" != "24558" ]]; then echo "ABORT: pool code size $CODE_SIZE != 24558"; exit 1; fi
CODEHASH="$(cast keccak "$CODE")"
if [[ "${CODEHASH,,}" != "0x96982ea9fe7b660077cc57ef16a0e069d1240231fa3b17024a524bada6ee8c34" ]]; then
  echo "ABORT: pool codehash $CODEHASH changed"; exit 1
fi
TOK="$(cast call "$POOL" 'Token()(address)' --rpc-url "$RPC_URL" | tr -d '\n')"
WRAP="$(cast call "$POOL" 'Wrap()(address)' --rpc-url "$RPC_URL" | tr -d '\n')"
if [[ "${TOK,,}" != "${TRY,,}" ]]; then echo "ABORT: Token() $TOK != TRY"; exit 1; fi
if [[ "${WRAP,,}" != "${fBNB,,}" ]]; then echo "ABORT: Wrap() $WRAP != fBNB"; exit 1; fi
REC_T="$(cast call "$POOL" 'getBalance(address)(uint256)' "$TRY" --rpc-url "$RPC_URL" | awk '{print $1}')"
REC_W="$(cast call "$POOL" 'getBalance(address)(uint256)' "$fBNB" --rpc-url "$RPC_URL" | awk '{print $1}')"
if [[ "$REC_T" != "707951832946855948" ]]; then echo "ABORT: record TRY $REC_T changed (pool already arbed)"; exit 1; fi
if [[ "$REC_W" != "995814709563578" ]]; then echo "ABORT: record fBNB $REC_W changed (pool already arbed)"; exit 1; fi
ACT_T="$(cast call "$TRY" 'balanceOf(address)(uint256)' "$POOL" --rpc-url "$RPC_URL" | awk '{print $1}')"
ACT_W="$(cast call "$fBNB" 'balanceOf(address)(uint256)' "$POOL" --rpc-url "$RPC_URL" | awk '{print $1}')"
GAS_PRICE="$(cast gas-price --rpc-url "$RPC_URL")"
echo "Preflight OK: chain=56 pool=$POOL size=$CODE_SIZE codehash=$CODEHASH recTRY=$REC_T recfBNB=$REC_W actualTRY=$ACT_T actualfBNB=$ACT_W gasPriceWei=$GAS_PRICE"
echo "NOTE: VERDICT NO-GO — max gross ~0.0000192 BNB (0.0087 USD) is below gas and under 5 USD; SELL direction reverts ERR_MATH_APPROX. DO NOT expect profit."

if [[ "${CONFIRM_BROADCAST:-}" == "$CONFIRM" ]]; then
  if [[ -z "${PRIVATE_KEY:-}" ]]; then echo "ABORT: PRIVATE_KEY env var required for broadcast"; exit 2; fi
  echo "WARNING: broadcasting NO-GO loss-making demo with INPUT_WEI=$INPUT_WEI. Prefer private RPC (bloXroute Protect https://bsc.rpc.blxrbdn.com)."
  INPUT_WEI="$INPUT_WEI" forge script script/FegexPbc26Demo.s.sol:FegexPbc26Demo --rpc-url "$RPC_URL" --broadcast -vvvv
else
  echo "DRY-RUN mode (default). No transaction will be sent."
  echo "To broadcast after reading REPORT.md: CONFIRM_BROADCAST=$CONFIRM PRIVATE_KEY=<env> bash submit.sh"
  INPUT_WEI="$INPUT_WEI" forge script script/FegexPbc26Demo.s.sol:FegexPbc26Demo --rpc-url "$RPC_URL" --sender 0x0000000000000000000000000000000000000001 -vvv
fi
