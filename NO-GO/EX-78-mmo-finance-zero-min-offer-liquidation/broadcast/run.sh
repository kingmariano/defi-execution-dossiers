#!/usr/bin/env bash
# EX-78 guarded launcher: preflight + chain-id check + codehash check + dry-run default + confirm gate.
# VERDICT NO-GO at live state: Glasses NFT exit market is delisted/unobservable; package remains complete.
set -euo pipefail
cd "$(dirname "$0")"

MODE="--dry-run"
STAGE="${EX78_STAGE:-1}"
while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) MODE="--dry-run" ;;
    --broadcast) MODE="--broadcast" ;;
    --stage) shift; STAGE="${1:-}" ;;
    --help|-h) echo "Usage: $0 [--dry-run|--broadcast] [--stage 1|2]"; exit 0 ;;
    *) echo "ABORT: unknown arg $1" >&2; exit 2 ;;
  esac
  shift
done
case "$STAGE" in 1|2) ;; *) echo "ABORT: stage must be 1 or 2" >&2; exit 2;; esac

: "${RPC_URL:?ABORT: export RPC_URL (Ethereum mainnet chain id 1; keys never stored in files)}"
CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
if [ "$CHAIN_ID" != "1" ]; then echo "ABORT: chain-id=$CHAIN_ID expected 1 (Ethereum mainnet)" >&2; exit 1; fi
BLOCK="$(cast block-number --rpc-url "$RPC_URL")"
BASEFEE="$(cast block "$BLOCK" --field baseFeePerGas --rpc-url "$RPC_URL" | awk '{print $1}')"

MTROLLER=0xB960a46A104bA43d20007a2A63C327F58AFbCa40
METHER=0xDdf26F3529CA4dC30f484b4F9d3A7ce0b7BD1562
MNFT=0x628edd22D7064f8983674cc10b667288E4a3C968
AUCTION=0xEAAd05Ad0D315f4c9D01D523Ded8bc5a84117396
GLASSES=0xe1A6c315Ea52cC5A80AC312096fEAf490E80a410
MTOKEN=0x2000000000000000003628EDd22D7064F8983674cc10b667288e4a3c968
ETHID=0x1000000000000000001ddf26f3529ca4dc30f484b4f9d3a7ce0b7bd1562
BORROWER=0x8d481496C355f5D4318618A8365aB1D51D440a2C

check_hash() {
  local label="$1" addr="$2" expected="$3" actual
  actual="$(cast keccak "$(cast code "$addr" --rpc-url "$RPC_URL")")"
  if [ "$actual" != "$expected" ]; then echo "ABORT: $label codehash mismatch actual=$actual expected=$expected" >&2; exit 1; fi
}
check_hash mtroller "$MTROLLER" 0x726e258e42bd1c71e31cd392bf433f631706cbab37b50dd24846d8923a5b4ab5
check_hash mether "$METHER" 0x562d7d5882bacd83a927bf6dd025df9c9e15271f716902c4ed56ce828424b896
check_hash mnft "$MNFT" 0x46ce55959f3f4efafaffa1520db0cf571e3e3bd97bf9b873b6bbe69b1dc9a526
check_hash auction "$AUCTION" 0x69bd2e36eb56c1c22f1db28fb4a534c1f67430517e8eae886e7ea18f358de424
check_hash glasses "$GLASSES" 0x28cd42e2dc53aee6399e436c925df240998ffa5fd3b011498d8ee7c7a7c3dcba

DEBT="$(cast call "$METHER" 'borrowBalanceStored(address,uint240)(uint256)' "$BORROWER" "$ETHID" --rpc-url "$RPC_URL" | awk '{print $1}')"
ACC="$(cast call "$METHER" 'accrualBlockNumber(uint240)(uint256)' "$ETHID" --rpc-url "$RPC_URL" | awk '{print $1}')"
ALLOWED="$(cast call "$MTROLLER" 'liquidateERC721Allowed(uint240)(uint256)' "$MTOKEN" --rpc-url "$RPC_URL" | awk '{print $1}')"
GRACE="$(cast call "$MNFT" 'lastBlockGracePeriod(uint240)(uint256)' "$MTOKEN" --rpc-url "$RPC_URL" | awk '{print $1}')"
OFFERS="$(cast call "$AUCTION" 'getCurrentOfferCount(uint240)(uint256)' "$MTOKEN" --rpc-url "$RPC_URL" | awk '{print $1}')"
MAXOFFER="$(cast call "$AUCTION" 'getMaxOffer(uint240)(uint256)' "$MTOKEN" --rpc-url "$RPC_URL" | awk '{print $1}')"
MOWNER="$(cast call "$MNFT" 'ownerOf(uint256)(address)' "$(cast to-dec "$MTOKEN")" --rpc-url "$RPC_URL" | awk '{print $1}')"
NFTOWNER="$(cast call "$GLASSES" 'ownerOf(uint256)(address)' 4 --rpc-url "$RPC_URL" | awk '{print $1}')"
PRICE="$(cast call "$MTROLLER" 'getPrice(uint240)(uint256)' "$MTOKEN" --rpc-url "$RPC_URL" | awk '{print $1}')"

echo "EX-78 preflight"
echo "  chain_id=1 block=$BLOCK basefee_wei=$BASEFEE stage=$STAGE"
echo "  accrualBlock=$ACC debt=$DEBT liquidateAllowed=$ALLOWED price_oracle=$PRICE"
echo "  grace_end=$GRACE offers=$OFFERS maxOffer=$MAXOFFER mNFT_owner=$MOWNER nft4_owner=$NFTOWNER"
echo "  NO-GO: MMO Glasses NFT #4 has no observable exit market (OpenSea DelistedCollection/Item; 9 minted; 0 secondary sales)."
echo "  Required capital ~0.01 ETH bid (~\$14.79) + gas; grace period = 10,000 blocks (~33.3 h)."

if [ "$MODE" = "--dry-run" ]; then
  if [ "$STAGE" = "1" ] && [ "$GRACE" != "0" ]; then
    echo "ABORT: grace period already started (lastBlockGracePeriod=$GRACE); do not overwrite/race. Re-run preflight."
    exit 1
  fi
  if [ "$STAGE" = "2" ]; then
    if [ "$GRACE" = "0" ] || [ "$BLOCK" -le "$GRACE" ]; then
      echo "ABORT: stage 2 requires block > grace_end ($GRACE); currently block=$BLOCK. Stage 1 must land first and 10,000 blocks must pass."
      exit 1
    fi
  fi
  echo "  mode=DRY_RUN (local fork simulation only; no signing, no broadcast)"
  ATK="${ATTACKER_ADDRESS:-0x00000000000000000000000000000000000a11ce}"
  DRY_RUN=1 EX78_STAGE="$STAGE" ATTACKER_ADDRESS="$ATK" forge script script/Ex78Liquidation.s.sol:Ex78Liquidation --rpc-url "$RPC_URL" -vvvv
  echo "DRY-RUN complete. No transaction broadcast."
  exit 0
fi

# Broadcast-mode gates
BROADCAST_RPC_URL="${BROADCAST_RPC_URL:-REDACTED}"
if [ "${CONFIRM_BROADCAST:-}" != "YES_BROADCAST_EX78" ]; then echo "ABORT: broadcast requires CONFIRM_BROADCAST=YES_BROADCAST_EX78" >&2; exit 1; fi
if [ "${ACKNOWLEDGE_NO_GO:-}" != "YES_I_UNDERSTAND_NO_EXIT_EX78" ]; then
  echo "ABORT: verdict is NO-GO (no observable NFT exit). Set ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_NO_EXIT_EX78 to override (NOT RECOMMENDED)." >&2; exit 1
fi
: "${PRIVATE_KEY:?ABORT: export PRIVATE_KEY locally for broadcast (never store it in a file)}"
BC=$(cast chain-id --rpc-url "$BROADCAST_RPC_URL")
if [ "$BC" != "1" ]; then echo "ABORT: BROADCAST_RPC_URL chain-id=$BC expected 1" >&2; exit 1; fi
if [ "$STAGE" = "2" ]; then : "${EX78_EXECUTOR:?ABORT: export EX78_EXECUTOR (stage-1 Ex78Executor address)}"; fi
echo "  broadcast_rpc=private endpoint (default Flashbots Protect); chain_id=1 stage=$STAGE"
DRY_RUN=0 EX78_ACK_NO_GO=1 EX78_STAGE="$STAGE" forge script script/Ex78Liquidation.s.sol:Ex78Liquidation --rpc-url "$BROADCAST_RPC_URL" --broadcast -vvvv
echo "BROADCAST complete."
