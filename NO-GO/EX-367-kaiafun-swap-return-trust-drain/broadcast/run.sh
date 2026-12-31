#!/usr/bin/env bash
# EX-367 KaiaFun diamond swap-return trust drain (Kaia mainnet, chain id 8217).
# TWO BLOCK EXECUTION REQUIRED: step mint in block N; step drain must be in a later block N+1
# (KaiaFun enforces "one block, one function"; same-block sell reverts).
# Default: preflight + fork simulation (NO signing, NO broadcast).
# Broadcast requires --broadcast AND CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX367, PRIVATE_KEY,
# PRIVATE_RPC_URL (direct Kaia node; no private mempool exists), STEP=mint|drain, RPC_URL.
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"
if [ "${1:-}" = "--broadcast" ]; then MODE="broadcast"; elif [ -n "${1:-}" ]; then
  echo "usage: $0 [--broadcast]" >&2; exit 2
fi

: "${RPC_URL:?set RPC_URL to a Kaia mainnet read RPC}"

DIAMOND=0x080F8b793FE69Fe9e65b5aE17b10F987c95530Bf
WKLAY=0x19Aac5f612f524B754CA7e7c41cbFa2E981A4432
EXPECTED_DIAMOND_CODEHASH=0x9552e6cf463c18d3d58c1685a7a47ce9be9191c6014b0ad8ee518f3f463a33f8
EXPECTED_FACET_CODEHASH=0x0f9dcc7c4b2eb4087c32548f8efeecc3b59f75a9abe7c6ae59c9544f0a79e942
FACET=0x7bfdb9245b6016635cfbfcc87fd43a51ff5e1b1b

CHAIN_ID=$(cast chain-id --rpc-url "$RPC_URL")
[ "$CHAIN_ID" = "8217" ] || { echo "ABORT: chain id $CHAIN_ID != 8217"; exit 1; }
BLOCK=$(cast block-number --rpc-url "$RPC_URL")
WKBAL=$(cast call "$WKLAY" "balanceOf(address)(uint256)" "$DIAMOND" --rpc-url "$RPC_URL" | awk '{print $1}')
DHASH=$(cast keccak "$(cast code "$DIAMOND" --rpc-url "$RPC_URL")")
FHASH=$(cast keccak "$(cast code "$FACET" --rpc-url "$RPC_URL")")
OWNER=$(cast call "$DIAMOND" "owner()(address)" --rpc-url "$RPC_URL")

echo "PREFLIGHT chain=$CHAIN_ID block=$BLOCK diamond=$DIAMOND wklay_wei=$WKBAL owner=$OWNER"
echo "PREFLIGHT diamond_codehash=$DHASH facet_codehash=$FHASH"

[ "$DHASH" = "$EXPECTED_DIAMOND_CODEHASH" ] || { echo "ABORT: diamond codehash changed"; exit 1; }
[ "$FHASH" = "$EXPECTED_FACET_CODEHASH" ] || { echo "ABORT: trading facet codehash changed"; exit 1; }
[ "$WKBAL" = "1533647943202215857" ] || { echo "ABORT: diamond WKLAY $WKBAL != expected 1533647943202215857 (already drained or changed)"; exit 1; }
[ "${OWNER,,}" = "0x3321d87c0b42d75b40c93b60d6cdbdcc9d5604f5" ] || { echo "ABORT: owner changed ($OWNER)"; exit 1; }

cat <<'WARN'
EX-367 NO-GO: gross drain is 1.533647943202215277 WKLAY = ~$0.0364 at $0.02371/KAIA;
local net after ~2.15M gas * 27.5 gwei (~0.059 KAIA = ~$0.0014) is ~$0.0350, >140x below $5;
ETH-treasury net after bridge/exit minimums is ~$0. No private mempool exists on Kaia; mitigation is
minimal-latency direct-node submission and preflight balance check. Two blocks are mandatory.
WARN

if [ "$MODE" = "broadcast" ]; then
  [ "${CONFIRM_BROADCAST:-NO}" = "YES_I_UNDERSTAND_EX367" ] || { echo "ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX367"; exit 1; }
  : "${PRIVATE_KEY:?set PRIVATE_KEY in env}"
  : "${PRIVATE_RPC_URL:?set PRIVATE_RPC_URL to a direct Kaia node RPC}"
  STEP="${STEP:?set STEP=mint or STEP=drain}"
  BCAST_CHAIN=$(cast chain-id --rpc-url "$PRIVATE_RPC_URL")
  [ "$BCAST_CHAIN" = "8217" ] || { echo "ABORT: broadcast RPC chain id $BCAST_CHAIN != 8217"; exit 1; }
  SENDER=$(cast wallet address --private-key "$PRIVATE_KEY")
  if [ "$STEP" = "drain" ]; then
    : "${HELPER_ADDRESS:?set HELPER_ADDRESS from the STEP=mint deployment}"
    MITM=$(cast call "$HELPER_ADDRESS" "mintBlock()(uint256)" --rpc-url "$PRIVATE_RPC_URL" | awk '{print $1}')
    HOWNER=$(cast call "$HELPER_ADDRESS" "owner()(address)" --rpc-url "$PRIVATE_RPC_URL")
    BBLOCK=$(cast block-number --rpc-url "$PRIVATE_RPC_URL")
    echo "PREFLIGHT drain helper=$HELPER_ADDRESS owner=$HOWNER sender=$SENDER mintBlock=$MITM currentBlock=$BBLOCK"
    [ "${HOWNER,,}" = "${SENDER,,}" ] || { echo "ABORT: helper owner != sender"; exit 1; }
    [ "$BBLOCK" -gt "$MITM" ] || { echo "ABORT: wait one block (current $BBLOCK <= mintBlock $MITM)"; exit 1; }
  fi
  echo "BROADCASTING EX-367 STEP=$STEP from $SENDER via direct Kaia RPC"
  forge script script/Ex367.s.sol:Ex367Script --rpc-url "$PRIVATE_RPC_URL" --broadcast -vvvv
else
  echo "DRY-RUN (no signing, no broadcast): fork simulation at pinned Kaia block 236393763."
  forge test --match-path test/Ex367Fork.t.sol -vv
  echo "DRY-RUN complete: no transaction signed or broadcast."
fi
