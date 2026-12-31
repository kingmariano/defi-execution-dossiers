#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

MODE="${1:---dry-run}"
: "${RPC_URL:?export RPC_URL (Fantom Opera chain 250 RPC; no key-bearing URLs)}"
: "${PRIVATE_KEY:?export PRIVATE_KEY (never commit or echo)}"

CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
if [ "$CHAIN_ID" != "250" ]; then echo "ABORT: chain-id $CHAIN_ID != 250" >&2; exit 1; fi

ZAP="0x0027Ade05fB997453b8CaFcaEA207F2380ce78d3"
DMD="0x90E892FED501ae00596448aECF998C88816e5C0F"
WETH="0x74b23882a30290451A17c44f4F05243b6b58C76d"
EXPECTED_CODEHASH="0x718e9230588d04e2b489db8d66a7bab979c1e445dd637f319bd9755a93832d44"
CODEHASH="$(cast keccak "$(cast code --rpc-url "$RPC_URL" "$ZAP")")"
if [ "$CODEHASH" != "$EXPECTED_CODEHASH" ]; then echo "ABORT: Zap codehash changed: $CODEHASH" >&2; exit 1; fi
OWNER="$(cast call --rpc-url "$RPC_URL" "$ZAP" 'owner()(address)')"
if [ "${OWNER,,}" != "0x1173581bacc46453a2e83550c03fa8b996644b1c" ]; then echo "ABORT: Zap owner changed: $OWNER" >&2; exit 1; fi
NATIVE="$(cast balance --rpc-url "$RPC_URL" "$ZAP")"
DMD_BAL="$(cast call --rpc-url "$RPC_URL" "$DMD" 'balanceOf(address)(uint256)' "$ZAP" | awk '{print $1}')"
WETH_BAL="$(cast call --rpc-url "$RPC_URL" "$WETH" 'balanceOf(address)(uint256)' "$ZAP" | awk '{print $1}')"
echo "preflight: Zap native=$NATIVE DMD=$DMD_BAL WETH=$WETH_BAL owner=$OWNER codehash=$CODEHASH"
if [ "$NATIVE" -lt 1500000000000000000 ] || [ "$DMD_BAL" -lt 2000000000000000000000 ] || [ "$WETH_BAL" -lt 32000000000000 ]; then
  echo "ABORT: Zap custody below pinned thresholds (already drained or changed)" >&2; exit 1
fi
SENDER="$(cast wallet address --private-key "$PRIVATE_KEY")"
BAL="$(cast balance --rpc-url "$RPC_URL" "$SENDER")"
if [ "$BAL" -lt 10000000000000000 ]; then echo "ABORT: sender $SENDER lacks gas (<0.01 FTM)" >&2; exit 1; fi

if [ "$MODE" = "--dry-run" ]; then
  if [ -n "${FORK_BLOCK:-}" ]; then
    forge script src/ZapDrainer.s.sol:DarkMatterZapDrainScript --fork-url "$RPC_URL" --fork-block-number "$FORK_BLOCK" --slow -vvvv
  else
    forge script src/ZapDrainer.s.sol:DarkMatterZapDrainScript --fork-url "$RPC_URL" --slow -vvvv
  fi
elif [ "$MODE" = "--preflight-only" ]; then
  echo "preflight OK"
else
  echo "Refusing unknown mode '$MODE'; run without arguments for dry-run or use submit.sh for broadcast" >&2; exit 2
fi
