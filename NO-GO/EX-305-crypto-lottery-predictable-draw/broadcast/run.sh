#!/usr/bin/env bash
set -euo pipefail
# EX-305 Crypto Lottery (Polygon 137 / Celo 42220 / Avalanche 43114) guarded runner.
# Default = read-only / DRY-RUN simulation. NOT economically viable (net < $1 << $5 threshold).
# Usage:
#   export CHAIN=polygon|celo|avalanche RPC_URL=<archive_or_node_rpc>
#   ./run.sh status                  # read-only live preflight
#   ./run.sh simulate                # DRY-RUN fork simulation (no key needed)
#   ./run.sh run                     # DRY-RUN of the deploy+pwn+sweep tx batch (needs PRIVATE_KEY)
#   ./run.sh run --broadcast         # REAL broadcast; needs CONFIRM_BROADCAST=YES + PRIVATE_RPC_URL
# Never place key values in files; keys are read from environment only.

HERE="$(cd "$(dirname "$0")" && pwd)"
LOTTERY="0x80b313Be000c42f1f123C7FBd74654544818Ba7c"
CHAIN="${CHAIN:-polygon}"
CMD="${1:-simulate}"
FLAG="${2:-}"

case "$CHAIN" in
  polygon)   CHAIN_ID="137" ;;
  celo)      CHAIN_ID="42220" ;;
  avalanche) CHAIN_ID="43114" ;;
  *) echo "ABORT: CHAIN must be polygon|celo|avalanche" >&2; exit 2 ;;
esac
usage() { echo "Usage: CHAIN=polygon|celo|avalanche $0 [status|simulate|run] [--broadcast]"; }
[[ "$CMD" == "--help" || "$CMD" == "-h" ]] && { usage; exit 0; }
[[ -n "${RPC_URL:-}" ]] || { echo "ABORT: RPC_URL env not set" >&2; exit 2; }
RPC_CHAIN="$(cast chain-id --rpc-url "$RPC_URL")"
[[ "$RPC_CHAIN" == "$CHAIN_ID" ]] || { echo "ABORT: RPC_URL chain id $RPC_CHAIN != $CHAIN_ID" >&2; exit 3; }

preflight() {
  local code hash bal price secret ts
  code="$(cast code "$LOTTERY" --rpc-url "$RPC_URL")"
  hash="$(cast keccak "$code")"
  case "$CHAIN" in
    polygon)   EXPECT="0xcd7080085c486ceea07a37437c8abc63eca49b6f6ce837914d582c9b930f982a" ;;
    celo)      EXPECT="0x082a11801d926d02446b3e75ace1df5370c5eb5a5f2bafac1bd4ec412f06f667" ;;
    avalanche) EXPECT="0xb6df82f7f38920bb52bc0a5d5d722e6280baf4c364081c07782b6ccd54883db6" ;;
  esac
  [[ "$hash" == "$EXPECT" ]] || { echo "ABORT: lottery codehash changed: $hash" >&2; exit 4; }
  bal="$(cast balance "$LOTTERY" --rpc-url "$RPC_URL")"
  price="$(cast call "$LOTTERY" '_ticket_price()(uint256)' --rpc-url "$RPC_URL" | awk '{print $1}')"
  secret="$(cast storage "$LOTTERY" 30 --rpc-url "$RPC_URL")"
  ts="$(cast block latest --rpc-url "$RPC_URL" | awk '/^timestamp/{print $2}')"
  echo "chain=$CHAIN chain_id=$CHAIN_ID codehash=$hash lottery_balance_wei=$bal ticket_price_wei=$price secret_slot30=$secret latest_ts=$ts"
  [[ "$bal" -gt 0 ]] || { echo "ABORT: lottery native balance zero" >&2; exit 4; }
  echo "NOTE: gross extractable is <\$1.0 across all three chains; gas alone eats ~20%; NOT a viable GO."
}

if [[ "$CMD" == "status" ]]; then preflight; echo "status only; no tx built or broadcast"; exit 0; fi

if [[ "$CMD" == "simulate" ]]; then
  preflight
  echo "DRY-RUN fork simulation (no broadcast, no key needed)"
  (cd "$HERE" && CHAIN="$CHAIN" DRY_RUN=1 RPC_URL="$RPC_URL" forge script script/Execute.s.sol --tc ExecuteCryptoLottery -vv)
  exit 0
fi

if [[ "$CMD" != "run" ]]; then usage; exit 2; fi
[[ -n "${PRIVATE_KEY:-}" ]] || { echo "ABORT: PRIVATE_KEY env not set" >&2; exit 5; }
SENDER="$(cast wallet address --private-key "$PRIVATE_KEY")"
preflight
echo "chain=$CHAIN sender=$SENDER dry_run=$([[ "$FLAG" == "--broadcast" ]] && echo false || echo true)"
if [[ "$FLAG" == "--broadcast" ]]; then
  [[ "${CONFIRM_BROADCAST:-}" == "YES" ]] || { echo "ABORT: --broadcast requires CONFIRM_BROADCAST=YES" >&2; exit 7; }
  [[ -n "${PRIVATE_RPC_URL:-}" ]] || { echo "ABORT: --broadcast requires PRIVATE_RPC_URL (private/sequencer route)" >&2; exit 8; }
  PRIV_CHAIN="$(cast chain-id --rpc-url "$PRIVATE_RPC_URL")"
  [[ "$PRIV_CHAIN" == "$CHAIN_ID" ]] || { echo "ABORT: PRIVATE_RPC_URL chain id $PRIV_CHAIN != $CHAIN_ID" >&2; exit 3; }
  echo "BROADCAST via private RPC..."
  (cd "$HERE" && CHAIN="$CHAIN" DRY_RUN=0 PRIVATE_KEY="$PRIVATE_KEY" RPC_URL="$PRIVATE_RPC_URL" forge script script/Execute.s.sol --tc ExecuteCryptoLottery --rpc-url "$PRIVATE_RPC_URL" --broadcast -vv)
else
  echo "DRY-RUN tx batch simulation only (use --broadcast + CONFIRM_BROADCAST=YES to send)"
  (cd "$HERE" && CHAIN="$CHAIN" DRY_RUN=0 PRIVATE_KEY="$PRIVATE_KEY" RPC_URL="$RPC_URL" forge script script/Execute.s.sol --tc ExecuteCryptoLottery --rpc-url "$RPC_URL" -vv)
fi
