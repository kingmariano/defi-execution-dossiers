#!/usr/bin/env bash
# EX-313 MegaChad guarded launcher. VERDICT: NO-GO. Dry-run default; no keys required.
set -euo pipefail
cd "$(dirname "$0")"

MODE="--dry-run"
if [ $# -gt 0 ]; then MODE="$1"; fi
case "$MODE" in --dry-run|--broadcast) ;; *) echo "Usage: $0 [--dry-run|--broadcast]" >&2; exit 2;; esac

RPC_URL="${RPC_URL:?ABORT: export RPC_URL (MegaETH mainnet chain id 4326; no key-bearing URL in files)}"
export RPC_URL
NFT=0x1f1eFd3476b95091B9332b2d36a24bDE12CC6296
OWNER=0x85bf9272DEA7dff1781F71473187b96c6f2f370C
MC=0x374A17bd16B5cD76aaeFC9EAF76aE07e9aF3d888
MG=0x11d819Dbd6e9aF0b13A54e88EA411155764e3F46
PAIR=0x437a433534FF6e7712D7e0A03Fa6CE577EeA1fef
KUMBAYA=0x1C08A462E50532640441B4fC64385E610BA3a78D
H_NFT=0x12b3b1616722cb1fbe6275e580e07dca3263561fdd83f4e8320972dad4075d6a

CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
if [ "$CHAIN_ID" != "4326" ]; then echo "ABORT: chain-id=$CHAIN_ID expected 4326 (MegaETH)" >&2; exit 1; fi
BLOCK="$(cast block-number --rpc-url "$RPC_URL")"
ACTUAL_HASH="$(cast keccak "$(cast code "$NFT" --rpc-url "$RPC_URL")")"
if [ "$ACTUAL_HASH" != "$H_NFT" ]; then echo "ABORT: NFT codehash mismatch actual=$ACTUAL_HASH expected=$H_NFT" >&2; exit 1; fi
OWNER_LIVE="$(cast call "$NFT" 'owner()(address)' --rpc-url "$RPC_URL" | awk '{print $1}')"
if [ "${OWNER_LIVE,,}" != "${OWNER,,}" ]; then echo "ABORT: NFT owner changed: $OWNER_LIVE" >&2; exit 1; fi
RA="$(cast call "$PAIR" 'reserveA()(uint256)' --rpc-url "$RPC_URL" | awk '{print $1}')"
RB="$(cast call "$PAIR" 'reserveB()(uint256)' --rpc-url "$RPC_URL" | awk '{print $1}')"
KW="$(cast call 0x4200000000000000000000000000000000000006 'balanceOf(address)(uint256)' "$KUMBAYA" --rpc-url "$RPC_URL" | awk '{print $1}')"
KM="$(cast call "$MC" 'balanceOf(address)(uint256)' "$KUMBAYA" --rpc-url "$RPC_URL" | awk '{print $1}')"
GP="$(cast gas-price --rpc-url "$RPC_URL")"

echo "EX-313 preflight (NO-GO: no realizable exit)"
echo "  chain_id=4326 block=$BLOCK NFT=$NFT codehash=$ACTUAL_HASH owner=$OWNER_LIVE"
echo "  MegaChadLP reserves MC_wei=$RA MG_wei=$RB (840 MC / 42 MG at pin; exit cap < 840 MC ~ \$0.00125)"
echo "  Kumbaya 1% MC/WETH pool WETH_wei=$KW MC_wei=$KM gas_price_wei=$GP"
echo "  NFT no observable market/bids; avoided burn 225,000 MC ~ \$0.335 not cash; realizable net now = \$0."
echo "  valid-POST mint response UNVERIFIED (read-only constraint); even if true, exit cap << \$5."

if [ "$MODE" = "--dry-run" ]; then
  echo "  mode=DRY_RUN (read-only preflight + local Foundry preflight; sends no POST, no tx)"
  python3 ipfs_mint_client.py --dry-run
  forge script script/MegaChadPreflight.s.sol:MegaChadPreflight --rpc-url "$RPC_URL" -vvv
  echo "DRY-RUN complete. No valid POST sent, no transaction broadcast."
  exit 0
fi

if [ "${CONFIRM_BROADCAST:-}" != "YES_I_UNDERSTAND_EX313_NO_GO" ] || [ "${ACKNOWLEDGE_NO_GO:-}" != "YES_I_UNDERSTAND_EX313_NO_GO" ]; then
  echo "ABORT: broadcast requires CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX313_NO_GO and ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_EX313_NO_GO" >&2; exit 1
fi
: "${BURNER_ADDRESS:?ABORT: export BURNER_ADDRESS=0x... public recipient address (no key needed)}"
echo "  WARNING: sending valid POST is state-changing on third-party server; it mints an NFT (NO-GO economics)."
python3 ipfs_mint_client.py --broadcast
echo "BROADCAST complete (off-chain HTTP request)."
