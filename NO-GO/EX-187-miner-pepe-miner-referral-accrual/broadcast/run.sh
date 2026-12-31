#!/usr/bin/env bash
# EX-187 Miner PEPE (BSC chain 56) guarded launcher.
# Default: DRY-RUN (no key needed, no tx signed/broadcast). Fork-reproduces 7d/30d path.
# VERDICT NO-GO: net ~$0.40 (7d) / ~$0.62 (30d best) < $5; 7-day lock; hard cap pool ~$0.87.
# Broadcast requires --broadcast + PHASE + PRIVATE_KEY + explicit NO-GO acknowledgements.
set -euo pipefail
cd "$(dirname "$0")"

MODE="${1:---dry-run}"
if [[ "$MODE" != "--dry-run" && "$MODE" != "--broadcast" ]]; then
  echo "Usage: $0 [--dry-run|--broadcast]" >&2
  exit 2
fi
: "${RPC_URL:?set RPC_URL to a BSC mainnet RPC (chain id 56)}"

EXP_MINER="0x909962f85265fc47115f9b99a28d193323576f382d0215ea7564585fb04c6a98"
EXP_TOKENMINER="0x46295cf85c89a7b2c5578bb0fdb971a695fe321560a1fcb19c42e1abcfe145fd"
EXP_PROXY="0xfc1ea81db44e2de921b958dc92da921a18968ff3f3465bd475fb86dd1af03986"
MINER=0x93Fb89601B5C3253b50c8d650C11bDfe5FB7EE3F

chain_id=$(cast chain-id --rpc-url "$RPC_URL")
if [[ "$chain_id" != "56" ]]; then
  echo "ABORT: chain id=$chain_id expected 56 (BSC)" >&2
  exit 1
fi
check_hash() {
  local addr="$1" expected="$2" name="$3" actual
  actual=$(cast codehash --rpc-url "$RPC_URL" "$addr")
  [[ "$actual" == "$expected" ]] || { echo "ABORT: $name codehash mismatch expected=$expected actual=$actual" >&2; exit 1; }
}
check_hash "$MINER" "$EXP_MINER" "PepeMiner BNB"
check_hash 0x26e6B07013748a1C9C12ff17A51A95e40456689C "$EXP_TOKENMINER" "PepeMinerToken MPEPE"
check_hash 0x18951EEe359A98fFC22b7F22641Db6E7f8571A5A "$EXP_TOKENMINER" "PepeMinerToken CAKE"
check_hash 0x0E7F2229F4741a2Df3EC47c341D3605e2a984F7d "$EXP_PROXY" "InGamePepeReward proxy"

BLOCK=$(cast block-number --rpc-url "$RPC_URL")
TS=$(cast block "$BLOCK" --rpc-url "$RPC_URL" -f timestamp)
POOL=$(cast balance --rpc-url "$RPC_URL" "$MINER")
GAS=$(cast gas-price --rpc-url "$RPC_URL")
echo "EX-187 preflight"
echo "  chain_id=$chain_id block=$BLOCK ts=$TS gas_price_wei=$GAS"
echo '  miner_pool_balance_wei='"$POOL"' (~0.001903 BNB = ~$0.87 hard cap)'
echo '  NO-GO: 7-day 50% pool deposit net ~$0.40 after gas; 30-day best net ~$0.62; < $5 threshold.'
echo "  explorer: https://bscscan.com/address/$MINER"
if [[ "$POOL" == "0" ]]; then echo "ABORT: miner pool empty" >&2; exit 1; fi

if [[ "$MODE" == "--dry-run" ]]; then
  echo "  mode=DRY_RUN (no key, no tx signed/broadcast)"
  forge test --match-path test/EX187Fork.t.sol -vv
  echo "  read-only phase plan:"
  DRY_RUN=1 PHASE=plan RPC_URL="$RPC_URL" forge script script/EX187Phases.s.sol:EX187Phases --rpc-url "$RPC_URL" -vv
  echo "DRY-RUN complete. No transaction signed or broadcast."
  exit 0
fi

: "${PRIVATE_KEY:?set PRIVATE_KEY (main EOA A, env only) for --broadcast}"
: "${PHASE:?set PHASE=buy|refSell|sell for --broadcast}"
if [[ "${CONFIRM_BROADCAST:-}" != "YES_I_UNDERSTAND_EX187" ]]; then
  echo "ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX187" >&2
  exit 1
fi
if [[ "${ACKNOWLEDGE_NO_GO:-}" != "YES_I_UNDERSTAND_NO_GO" ]]; then
  echo "ABORT: NO-GO dossier. Set ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_NO_GO (NOT RECOMMENDED)" >&2
  exit 1
fi
case "$PHASE" in
  buy) : "${REF_ADDRESS:?set REF_ADDRESS (second controlled address R) for buy}" ;;
  refSell) : "${REF_PRIVATE_KEY:?set REF_PRIVATE_KEY (env only) for refSell}" ;;
  sell) ;;
  *) echo "ABORT: PHASE must be buy|refSell|sell" >&2; exit 2 ;;
esac
if [[ -n "${BROADCAST_RPC_URL:-}" ]]; then
  BC=$(cast chain-id --rpc-url "$BROADCAST_RPC_URL"); [[ "$BC" == "56" ]] || { echo "ABORT: BROADCAST_RPC_URL chain=$BC" >&2; exit 1; }
  export RPC_URL="$BROADCAST_RPC_URL"
fi
echo "  mode=BROADCAST PHASE=$PHASE (NO-GO acknowledged)"
export DRY_RUN=0 PHASE="$PHASE" RPC_URL="$RPC_URL" PRIVATE_KEY="$PRIVATE_KEY"
[ -n "${REF_ADDRESS:-}" ] && export REF_ADDRESS
[ -n "${REF_PRIVATE_KEY:-}" ] && export REF_PRIVATE_KEY
[ -n "${DEPOSIT_WEI:-}" ] && export DEPOSIT_WEI
forge script script/EX187Phases.s.sol:EX187Phases --rpc-url "$RPC_URL" --broadcast -vv
echo "BROADCAST PHASE=$PHASE complete. NO-GO: expected net <$5 and 7-day lock."
