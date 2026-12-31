#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

RPC_URL="${RPC_URL:-https://bsc-rpc.publicnode.com}"
export RPC_URL
MARKET="0x1EafA94080dc90DBf604F5f88284EAaa77A45216"
NFT="0xF5db804101d8600c26598A1Ba465166c33CdAA4b"
CONFIRM="YES_I_UNDERSTAND_EX302_NO_GO"
LISTING_ID="${LISTING_ID:-816}"

echo "== EX-302 AirNFTs cancelled-listing demo (NO-GO; dry-run default) =="
CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
if [[ "$CHAIN_ID" != "56" ]]; then echo "ABORT: chain id $CHAIN_ID != 56"; exit 1; fi

CODE="$(cast code "$MARKET" --rpc-url "$RPC_URL")"
CODE_SIZE=$(( (${#CODE} - 2) / 2 ))
if [[ "$CODE_SIZE" != "6423" ]]; then echo "ABORT: market code size $CODE_SIZE != 6423"; exit 1; fi
CODEHASH="$(cast keccak "$CODE")"
if [[ "${CODEHASH,,}" != "0xa52184f09b68c558083f166d9ad7ca3f91c5476aa08f3b214c9fb27b2767ab29" ]]; then
  echo "ABORT: market codehash $CODEHASH changed"; exit 1
fi

INV="$(cast call "$MARKET" 'inventories(uint256)(address,uint256,uint256,address,uint256,uint256,uint256)' "$LISTING_ID" --rpc-url "$RPC_URL")"
SELLER="$(echo "$INV" | sed -n '1p' | awk '{print $1}')"
PRICE="$(echo "$INV" | sed -n '2p' | awk '{print $1}')"
STATUS="$(echo "$INV" | sed -n '3p' | awk '{print $1}')"
NFTADDR="$(echo "$INV" | sed -n '4p' | awk '{print $1}')"
TOKENID="$(echo "$INV" | sed -n '5p' | awk '{print $1}')"
if [[ "$STATUS" != "3" ]]; then echo "ABORT: listing status $STATUS != 3 (not cancelled fillable)"; exit 1; fi
if [[ "${NFTADDR,,}" != "${NFT,,}" ]]; then echo "ABORT: unexpected NFT $NFTADDR"; exit 1; fi
OWNER="$(cast call "$NFT" 'ownerOf(uint256)(address)' "$TOKENID" --rpc-url "$RPC_URL" | tr -d '\n')"
if [[ "${OWNER,,}" != "${SELLER,,}" ]]; then echo "ABORT: seller no longer owns token"; exit 1; fi
APPROVED="$(cast call "$NFT" 'isApprovedForAll(address,address)(bool)' "$SELLER" "$MARKET" --rpc-url "$RPC_URL" | tr -d '\n')"
if [[ "${APPROVED,,}" != "true" ]]; then echo "ABORT: seller approval revoked"; exit 1; fi

echo "Preflight OK: chain=56 market=$MARKET size=$CODE_SIZE listing=$LISTING_ID status=$STATUS seller=$SELLER tokenId=$TOKENID priceWei=$PRICE"
echo "NOTE: VERDICT NO-GO — active asks are not bids; no observable exit; DO NOT expect profit."

if [[ "${CONFIRM_BROADCAST:-}" == "$CONFIRM" ]]; then
  if [[ -z "${PRIVATE_KEY:-}" ]]; then echo "ABORT: PRIVATE_KEY env var required for broadcast"; exit 2; fi
  echo "WARNING: broadcasting NO-GO demo buy of cancelled listing $LISTING_ID."
  LISTING_ID="$LISTING_ID" forge script script/AirNFTsCancelledListingDemo.s.sol:AirNFTsCancelledListingDemo --rpc-url "$RPC_URL" --broadcast -vvvv
else
  echo "DRY-RUN mode (default). No transaction will be sent."
  echo "To broadcast after reading REPORT.md: CONFIRM_BROADCAST=$CONFIRM PRIVATE_KEY=<env> bash submit.sh"
  LISTING_ID="$LISTING_ID" forge script script/AirNFTsCancelledListingDemo.s.sol:AirNFTsCancelledListingDemo --rpc-url "$RPC_URL" -vvv
fi
