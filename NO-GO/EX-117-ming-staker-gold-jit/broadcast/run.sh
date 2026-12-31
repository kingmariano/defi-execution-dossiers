#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

MODE="${1:---dry-run}"
: "${RPC_URL:?export RPC_URL (BSC chain 56 RPC; no key-bearing URLs)}"
: "${PRIVATE_KEY:?export PRIVATE_KEY (never commit or echo)}"

CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
if [ "$CHAIN_ID" != "56" ]; then echo "ABORT: chain-id $CHAIN_ID != 56" >&2; exit 1; fi

TREASURY="0x427992090a24122Df5b77b5cC259804af7Ad8844"
STAKING="0x9515533189751237D92A77068a61D1D100ABd966"
XAUT="0x21cAef8A43163Eea865baeE23b9C2E327696A3bf"
PAIR="0x14BaCB4C10578c6D561b22244b3f5bF0dF1764c8"
TREASURY_CODEHASH="0x84b9489d58d39c70e79386944b078d872a754390fa2bea4028e08baf2e544bb2"
STAKING_CODEHASH="0xf80c9db646f4362e5de0ce417016e17e3f76f8b41efeb31e72e73fb5c9a6f9ed"
TC="$(cast keccak "$(cast code --rpc-url "$RPC_URL" "$TREASURY")")"
SC="$(cast keccak "$(cast code --rpc-url "$RPC_URL" "$STAKING")")"
if [ "$TC" != "$TREASURY_CODEHASH" ] || [ "$SC" != "$STAKING_CODEHASH" ]; then echo "ABORT: Treasury/Staking codehash changed ($TC / $SC)" >&2; exit 1; fi
GOLD="$(cast call --rpc-url "$RPC_URL" "$TREASURY" 'stakerGoldHeld()(uint256)' | awk '{print $1}')"
STAKED="$(cast call --rpc-url "$RPC_URL" "$STAKING" 'totalStaked()(uint256)' | awk '{print $1}')"
SX="$(cast call --rpc-url "$RPC_URL" "$XAUT" 'balanceOf(address)(uint256)' "$STAKING" | awk '{print $1}')"
echo "preflight: stakerGoldHeld=$GOLD totalStaked=$STAKED stakingXAUT=$SX"
if [ "$GOLD" -eq 0 ] || [ "$STAKED" -eq 0 ] || [ "$SX" -lt "$GOLD" ]; then
  echo "ABORT: pending gold consumed, no stakers, or Staking XAUT insufficient" >&2; exit 1
fi
if [ "$GOLD" -ne 344 ]; then echo "ABORT: stakerGoldHeld changed from pinned 344; re-simulate and recompute economics before broadcasting" >&2; exit 1; fi
RES="$(cast call --rpc-url "$RPC_URL" "$PAIR" 'getReserves()(uint112,uint112,uint32)')"
echo "pair reserves: $RES"
SENDER="$(cast wallet address --private-key "$PRIVATE_KEY")"
BAL="$(cast balance --rpc-url "$RPC_URL" "$SENDER")"
if [ "$BAL" -lt 3200000000000000 ]; then echo "ABORT: sender $SENDER needs >=0.0032 BNB (0.003 value + gas)" >&2; exit 1; fi

if [ "$MODE" = "--dry-run" ]; then
  if [ -n "${FORK_BLOCK:-}" ]; then
    forge script src/MingJitDrainer.s.sol:MingJitDrainScript --fork-url "$RPC_URL" --fork-block-number "$FORK_BLOCK" --slow -vvvv
  else
    forge script src/MingJitDrainer.s.sol:MingJitDrainScript --fork-url "$RPC_URL" --slow -vvvv
  fi
elif [ "$MODE" = "--preflight-only" ]; then
  echo "preflight OK"
else
  echo "Refusing unknown mode '$MODE'; run without arguments for dry-run or use submit.sh for broadcast" >&2; exit 2
fi
