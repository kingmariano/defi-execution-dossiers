#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
MODE="${1:---dry-run}"
: "${RPC_URL:?export RPC_URL (Base chain 8453 RPC; no key-bearing URLs)}"
: "${PRIVATE_KEY:?export PRIVATE_KEY (funded Base EOA key; never commit)}"

CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
if [ "$CHAIN_ID" != "8453" ]; then echo "ABORT: chain-id $CHAIN_ID != 8453" >&2; exit 1; fi

OLD_IMPL="0x7219cECaA0923dDfE7cDB3b782Aff7a69A2Ae478"
EXPECTED_HASH="0x535645eb6a46345b43586bfe9f535412161c01498c3cbabf0dd66f789ac4f480"
CODEHASH="$(cast keccak "$(cast code --rpc-url "$RPC_URL" "$OLD_IMPL")")"
if [ "$CODEHASH" != "$EXPECTED_HASH" ]; then echo "ABORT: old impl codehash changed ($CODEHASH)" >&2; exit 1; fi
BAL="$(cast balance --rpc-url "$RPC_URL" "$OLD_IMPL")"
if [ "$BAL" -lt 10000000000000000 ]; then echo "ABORT: old impl balance $BAL < 0.01 ETH (already drained/changed)" >&2; exit 1; fi
if [ "$BAL" -ne 10000000000000000 ]; then echo "ABORT: old impl balance $BAL != pinned 10000000000000000; re-price before broadcast" >&2; exit 1; fi

K="${K:-2}"
if [ "$K" -lt 2 ] || [ "$K" -gt 101 ]; then echo "ABORT: K must be 2..101" >&2; exit 1; fi
if [ $((10000000000000000 % (K - 1))) -ne 0 ]; then echo "ABORT: K-1 must divide 1e16 (use 2,3,5,11,21,51,101)" >&2; exit 1; fi
V=$((10000000000000000 / (K - 1)))
SENDER="$(cast wallet address --private-key "$PRIVATE_KEY")"
SBAL="$(cast balance --rpc-url "$RPC_URL" "$SENDER")"
echo "preflight: old_impl=$OLD_IMPL balance=$BAL codehash=$CODEHASH K=$K msg_value_wei=$V sender=$SENDER sender_balance=$SBAL"
if ! python3 -c 'import sys; sys.exit(0 if int(sys.argv[1]) >= int(sys.argv[2]) else 1)' "$SBAL" $((V + 100000000000000)); then
  echo "ABORT: sender needs >= msg_value + 0.0001 ETH for gas" >&2; exit 1
fi

if [ "$MODE" = "--dry-run" ]; then
  export K
  if [ -n "${FORK_BLOCK:-}" ]; then
    forge script src/KwentaDrain.s.sol:KwentaDrainScript --fork-url "$RPC_URL" --fork-block-number "$FORK_BLOCK" --slow -vvvv
  else
    forge script src/KwentaDrain.s.sol:KwentaDrainScript --fork-url "$RPC_URL" --slow -vvvv
  fi
elif [ "$MODE" = "--preflight-only" ]; then
  echo "preflight OK"
else
  echo "Refusing unknown mode '$MODE'; run without args for dry-run or use submit.sh" >&2; exit 2
fi
