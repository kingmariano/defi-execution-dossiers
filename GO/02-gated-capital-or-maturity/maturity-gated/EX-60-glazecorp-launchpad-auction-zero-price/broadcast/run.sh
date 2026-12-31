#!/usr/bin/env bash
# EX-60 GlazeCorp zero-price auction guard: preflight + dry-run default + chain-id + timing gate.
# Verdict GO maturity_gated: next value-bearing zero windows 6.1h..36.34h from pin 143745762;
# next-zero sweep gross 653.787032 USDG (~$652 net); full vest gross 3552.376611 USDG (~$3547 net).
# Active competing buyers observed; use high PGA priority tip and re-check state immediately before broadcast.
set -euo pipefail
cd "$(dirname "$0")"

MODE="--dry-run"
AUCTION="${AUCTION:-0x07ce0B01318135464CFcAeb109770eBC056098Ff}"
while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run) MODE="--dry-run"; shift ;;
    --broadcast) MODE="--broadcast"; shift ;;
    --auction) AUCTION="${2:?missing auction address}"; shift 2 ;;
    *) echo "Usage: $0 [--dry-run|--broadcast] [--auction 0x...]" >&2; exit 2 ;;
  esac
done
export AUCTION

USDG="0x5fc5360D0400a0Fd4f2af552ADD042D716F1d168"

: "${RPC_URL:?set RPC_URL to a Robinhood Chain RPC (chain id 4663)}"
BROADCAST_RPC_URL="${BROADCAST_RPC_URL:-$RPC_URL}"

chain_id=$(cast chain-id --rpc-url "$RPC_URL")
if [[ "$chain_id" != "4663" ]]; then
  echo "ABORT: RPC_URL chain id=$chain_id expected 4663 (Robinhood Chain)" >&2
  exit 1
fi
block=$(cast block-number --rpc-url "$RPC_URL")
block_ts=$(cast block latest --rpc-url "$RPC_URL" | awk '/^timestamp/{print $2}')

code=$(cast code "$AUCTION" --rpc-url "$RPC_URL")
code_bytes=$(( (${#code}-2)/2 ))
if [[ "$code_bytes" -ne 3095 ]]; then
  echo "ABORT: AUCTION code size=$code_bytes expected 3095 (Auction family); not a GlazeCorp Auction or changed" >&2
  exit 1
fi

USDG_HASH=$(cast keccak "$(cast code "$USDG" --rpc-url "$RPC_URL")")
if [[ "$USDG_HASH" != "0x864cc9ad53b338b82da1f7cab85ab0b3d5c8861acb422b6fec63cf36234f36a6" ]]; then
  echo "ABORT: USDG runtime codehash changed: $USDG_HASH" >&2
  exit 1
fi

EID=$(cast call "$AUCTION" "epochId()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
PRICE=$(cast call "$AUCTION" "currentPrice()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
STARTED=$(cast call "$AUCTION" "epochStartedAt()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
DUR=$(cast call "$AUCTION" "epochDuration()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
RES=$(cast call "$AUCTION" "resonance()(address)" --rpc-url "$RPC_URL" | awk '{print $1}')
BAL=$(cast call "$USDG" "balanceOf(address)(uint256)" "$AUCTION" --rpc-url "$RPC_URL" | awk '{print $1}')
EARNED=$(cast call "$RES" "earnedRevenue(address)(uint256)" "$AUCTION" --rpc-url "$RPC_URL" | awk '{print $1}')
REMAIN=$(cast call "$RES" "remainingRevenue()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
ZERO_AT=$((STARTED + DUR))
CURRENT_TOTAL=$(python3 -c 'import sys; print(int(sys.argv[1])+int(sys.argv[2]))' "$BAL" "$EARNED")
TIME_LEFT=$((ZERO_AT - block_ts))

if [[ -z "${RECEIVER:-}" ]]; then
  if [[ "$MODE" == "--broadcast" ]]; then
    : "${PRIVATE_KEY:?set PRIVATE_KEY for --broadcast}"
    RECEIVER=$(cast wallet address --private-key "$PRIVATE_KEY")
  else
    RECEIVER="0x000000000000000000000000000000000000bEEF"
  fi
fi

echo "EX-60 preflight mode=$MODE"
echo "  chain_id=4663 block=$block timestamp=$block_ts"
echo "  auction=$AUCTION code_bytes=$code_bytes epochId=$EID currentPrice=$PRICE"
echo "  epochStartedAt=$STARTED epochDuration=$DUR zeroAt=$ZERO_AT time_left_sec=$TIME_LEFT"
echo "  resonance=$RES usdg_auction_balance=$BAL earnedRevenue=$EARNED current_total_usdg=$CURRENT_TOTAL resonance_remaining=$REMAIN"
echo "  receiver=$RECEIVER"
echo "  NOTE: zero price requires timestamp >= zeroAt; currentPrice remains 0 until any buy resets epoch."

if [[ "$MODE" == "--dry-run" ]]; then
  echo "  mode=DRY_RUN (no broadcast). Simulating zero-price buy on a local fork (warps to zeroAt)..."
  DRY_RUN=1 AUCTION="$AUCTION" RECEIVER="$RECEIVER" \
    forge script script/EX60Buy.s.sol:EX60Buy --rpc-url "$RPC_URL" -vvv
  echo "DRY-RUN complete. No transaction broadcast. Expected proceeds at zeroAt depend on elapsed stream accrual."
  exit 0
fi

# Broadcast gates: must be at/after zero timestamp and price must read exactly zero NOW.
: "${PRIVATE_KEY:?set PRIVATE_KEY for --broadcast}"
if [[ "${CONFIRM_BROADCAST:-}" != "YES_I_UNDERSTAND" ]]; then
  echo "ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND to broadcast" >&2
  exit 1
fi
if [[ "$block_ts" -lt "$ZERO_AT" || "$PRICE" != "0" ]]; then
  echo "ABORT: zero-price gate not open (timestamp=$block_ts zeroAt=$ZERO_AT currentPrice=$PRICE). Wait until timestamp >= $ZERO_AT; do not broadcast early (zero maximumPayment reverts)." >&2
  exit 1
fi
if [[ "$CURRENT_TOTAL" == "0" ]]; then
  echo "ABORT: auction+resonance currently hold no USDG for this auction" >&2
  exit 1
fi
bcast_chain=$(cast chain-id --rpc-url "$BROADCAST_RPC_URL")
if [[ "$bcast_chain" != "4663" ]]; then
  echo "ABORT: BROADCAST_RPC_URL chain id=$bcast_chain expected 4663" >&2
  exit 1
fi
echo "  broadcast_rpc=$BROADCAST_RPC_URL (Robinhood sequencer/public RPC; mempool private per docs, PGA orders by tip)"
echo "  priority_fee_wei=${PRIORITY_FEE_WEI:-100000000} (override with PRIORITY_FEE_WEI; higher tip bids in PGA rounds)"
echo "  CONFIRM_BROADCAST accepted; broadcasting zero-price buy..."
DRY_RUN=0 AUCTION="$AUCTION" RECEIVER="$RECEIVER" \
  forge script script/EX60Buy.s.sol:EX60Buy \
  --rpc-url "$BROADCAST_RPC_URL" --broadcast --priority-gas-price "${PRIORITY_FEE_WEI:-100000000}" -vvv
echo "BROADCAST complete. Verify USDG balance at https://robinhoodchain.blockscout.com/address/$RECEIVER"
