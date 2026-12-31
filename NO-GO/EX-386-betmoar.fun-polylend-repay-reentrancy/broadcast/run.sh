#!/usr/bin/env bash
# EX-386 Betmoar.fun PolyLend (Polygon chain id 137) guarded launcher.
# DEFAULT = DRY-RUN (no key, no tx signed/broadcast): fork recheck at pinned block.
# VERDICT NO-GO: current repay-enabled v2-v5 CTF collateral pays 0; winning 10 WCOL
# is frozen in v1 (missing linked InterestLib); historical $412 already drained.
# Broadcast requires --broadcast + CONFIRM_BROADCAST=YES + PRIVATE_KEY (env only),
# and aborts unless a positive-value CTF collateral balance exists in the target pool.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MODE="${1:---dry-run}"
if [[ "$MODE" != "--dry-run" && "$MODE" != "--broadcast" ]]; then
  echo "Usage: $0 [--dry-run|--broadcast]" >&2; exit 2
fi
RPC_URL="${PRIVATE_RPC_URL:-${RPC_URL:-https://polygon.gateway.tenderly.co}}"
CHAIN=$(cast chain-id --rpc-url "$RPC_URL")
if [[ "$CHAIN" != "137" ]]; then echo "ABORT: chain id $CHAIN != 137 (Polygon)" >&2; exit 3; fi

CTF=0x4D97DCd97eC945f40cF65F87097ACe5EA0476045
WCOL=0x3A3BD7bb9528E159577F7C2e685CC81A765002E2
V5=0x5a7624fBd9Ee6baF806c0C01E90e52025fE9e4Df
V4=0x7C4F0540706b794da456Dc49fc4E76517E2F1281
V3=0x4da214E6F0e53d44e6A08D29A67AF0CE0B1f9B7d
V2=0xe69C6088516cA18094985FC7f15A0162A9ee9e34
EXP_V5=0x996abe23aa11396fc27a52fdfadf8aa95cc7bafb3a7ed3c32bc1f1a668de7e9e
EXP_V4=0x4aa6e70bcedc246f18e8c666b51166a65680a5a8d837e864e3ea348f3bc0fdd6
EXP_V3=0xeb13ea1cae3c482908696317eaf4ca0aaea8dc6d47ba3107c2465c4df9df01c8
EXP_V2=0xcc093023117431ee5955cb2c0c1b63f0d107dc1d89c139195505527aab0ee8b7
EXP_CTF=0xbe524e094025c2a1122ccfbe3264e29fe662d7e0ae518b6926135c814405eceb
EXP_WCOL=0x99c62168488983e6ac023c62a6dca53acc7e8e902849fb72a9b08f29545dc474
check_hash() { local addr="$1" exp="$2" name="$3" got; got=$(cast codehash --rpc-url "$RPC_URL" "$addr"); [[ "$got" == "$exp" ]] || { echo "ABORT: $name codehash $got != $exp" >&2; exit 4; }; }
check_hash "$V5" "$EXP_V5" PolyLend_v5
check_hash "$V4" "$EXP_V4" PolyLend_v4
check_hash "$V3" "$EXP_V3" PolyLend_v3
check_hash "$V2" "$EXP_V2" PolyLend_v2
check_hash "$CTF" "$EXP_CTF" ConditionalTokens
check_hash "$WCOL" "$EXP_WCOL" WrappedCollateral
LIB=0xd9145CCE52D386f254917e481eB44e9943F39138
LIBCODE=$(cast code "$LIB" --rpc-url "$RPC_URL")
[[ "$LIBCODE" == "0x" ]] || { echo "ABORT: v1 linked library now has code; re-evaluate frozen 10 WCOL" >&2; exit 4; }

TARGET_POOL="${TARGET_POOL:-$V4}"
POSITION_ID="${POSITION_ID:-69236923620077691027083946871148646972011131466059644796654161903044970987404}"
CONDITION_ID="${CONDITION_ID:-0xc6485bb7ea46d7bb89beb9c91e7572ecfc72a6273789496f78bc5e989e4d1638}"
BAL=$(cast call "$CTF" "balanceOf(address,uint256)(uint256)" "$TARGET_POOL" "$POSITION_ID" --rpc-url "$RPC_URL" | awk '{print $1}')
DEN=$(cast call "$CTF" "payoutDenominator(bytes32)(uint256)" "$CONDITION_ID" --rpc-url "$RPC_URL" | awk '{print $1}')
NUM0=$(cast call "$CTF" "payoutNumerators(bytes32,uint256)(uint256)" "$CONDITION_ID" 0 --rpc-url "$RPC_URL" | awk '{print $1}')
VALUE=0; if [[ "$DEN" != "0" ]]; then VALUE=$(( BAL * NUM0 / DEN )); fi
BLOCK=$(cast block-number --rpc-url "$RPC_URL")
echo "EX-386 preflight block=$BLOCK chain=$CHAIN target=$TARGET_POOL pos=$POSITION_ID"
echo "  ctf_balance=$BAL payout_den=$DEN payout_num_yes=$NUM0 victim_value_raw_usdc6=$VALUE"
echo "  NO-GO current state: v2-v5 repay-enabled collateral pays 0; v1 10 WCOL frozen (library absent)."

if [[ "$MODE" == "--dry-run" ]]; then
  echo "DRY-RUN: running fork recheck at pin 99934018 (no transaction signed/broadcast)"
  cd "$SCRIPT_DIR"
  POLYGON_RPC="$RPC_URL" PIN="${PIN:-99934018}" forge test --match-path test/EX386Fork.t.sol -vv
  DRY_RUN=1 TARGET_POOL="$TARGET_POOL" POSITION_ID="$POSITION_ID" CONDITION_ID="$CONDITION_ID" \
    forge script script/EX386PolyLend.s.sol:EX386PolyLend --rpc-url "$RPC_URL" -vv
  echo "DRY-RUN complete. No transaction signed or broadcast."
  exit 0
fi

if [[ "${CONFIRM_BROADCAST:-}" != "YES" ]]; then echo "ABORT: set CONFIRM_BROADCAST=YES" >&2; exit 7; fi
if [[ "${ACKNOWLEDGE_NO_GO:-}" != "YES_I_UNDERSTAND_NO_GO" ]]; then echo "ABORT: NO-GO package. Set ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_NO_GO only if a new positive-value collateral deposit appeared" >&2; exit 7; fi
if [[ -z "${PRIVATE_KEY:-}" ]]; then echo "ABORT: PRIVATE_KEY env required" >&2; exit 2; fi
if [[ "$RPC_URL" == *"dkey="* || "$RPC_URL" == *"apikey="* || "$RPC_URL" == *"/v2/"* ]]; then echo "ABORT: key-bearing URL refused; use keyless RPC_URL or PRIVATE_RPC_URL" >&2; exit 7; fi
if (( VALUE <= 0 )); then echo "ABORT: NO-GO: target pool holds no positive-value CTF collateral for this position/condition (value_raw=$VALUE)" >&2; exit 5; fi
if [[ "$TARGET_POOL" == "0xa08c06A875e25fe58DFF61383be728324ce5554D" || "$TARGET_POOL" == "0xa08c06a875e25fe58dff61383be728324ce5554d" ]]; then echo "ABORT: v1 repay is frozen/borrower-only" >&2; exit 5; fi
export DRY_RUN=0 TARGET_POOL POSITION_ID CONDITION_ID RPC_URL
cd "$SCRIPT_DIR"
forge script script/EX386PolyLend.s.sol:EX386PolyLend --rpc-url "$RPC_URL" --broadcast --slow -vvvv
