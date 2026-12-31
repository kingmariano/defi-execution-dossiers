#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
MODE="${1:---dry-run}"
: "${RPC_URL:?export RPC_URL (Ethereum mainnet RPC; no key-bearing URLs in files)}"

CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
if [ "$CHAIN_ID" != "1" ]; then echo "ABORT: chain-id $CHAIN_ID != 1" >&2; exit 1; fi

check_hash() {
  local addr="$1" expected="$2" got
  got="$(cast keccak "$(cast code --rpc-url "$RPC_URL" "$addr")")"
  if [ "$got" != "$expected" ]; then
    echo "ABORT: codehash changed for $addr: $got != $expected" >&2; exit 1
  fi
}
check_hash 0xE53B5021D5d3864F811d6b2d982D5c099238056A 0x0f8509915e627ea579fc07a51814ed4ee1f6c41b9d611ecaba37f9fa6ecaf4bc
check_hash 0x7c701512FFC8C912bE92A4f054d93cf5AD87e452 0xa35c00edc16633f0e87b9bd110f4dc8cf0a9b1e9d7755638729633f1451998fc
check_hash 0xfd24629ebd30F82F8c4a1a6bC098fd2321b44BDb 0xd0b38a16ddd2bd217092ece006bdf1d1db0e7a026935e8ee873489ff9410d9b9

FIAS=0x1d64231E179f074BAA3f22d44a6Ca3a2670b2709
for p in 0x2e76e0B3bb0A71EC913e12a99e5B8CC2F71207Fd 0x7A9ECcc3ED80bd0f028044e1fdEA05ee5655A4C8 0xC2A0dB4d8dd48db343CFe4Ae151AC975F5A08a75; do
  b="$(cast call --rpc-url "$RPC_URL" "$FIAS" 'balanceOf(address)(uint256)' "$p" | awk '{print $1}')"
  echo "preflight proxy $p FIAS=$b"
  if [ "$b" = "0" ]; then echo "ABORT: FIAS balance zero for $p" >&2; exit 1; fi
done

if [ "$MODE" = "--preflight-only" ]; then echo "preflight OK"; exit 0; fi
if [ "$MODE" != "--dry-run" ]; then echo "ABORT: unknown mode '$MODE' (use --dry-run, --preflight-only, or submit.sh)" >&2; exit 2; fi

BLOCK="${FORK_BLOCK:-26740698}"
echo "Dry-run only (NO-GO; no keys read, no broadcast). Fork block $BLOCK; expected net negative (~-\$0.18 if executed)."
forge script script/FiasVestDrain.s.sol:FiasVestDrainScript --fork-url "$RPC_URL" --fork-block-number "$BLOCK" -vv
