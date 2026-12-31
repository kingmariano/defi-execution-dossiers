#!/usr/bin/env bash
set -euo pipefail
# EX-304 CatsApes (Kava 2222) guarded runner. Default = read-only / DRY-RUN simulation.
# Usage:
#   ./run.sh status                  # read-only live preflight
#   ./run.sh simulate                # DRY-RUN fork simulation (no key needed)
#   ./run.sh stage 1                 # DRY-RUN deploy attacker
#   ./run.sh stage 2                 # DRY-RUN seed deposit (requires PRIVATE_KEY + ATTACKER)
#   ./run.sh stage 3                 # DRY-RUN harvest (requires PRIVATE_KEY + ATTACKER + matured seed)
#   ./run.sh stage N --broadcast     # REAL broadcast; requires CONFIRM_BROADCAST=YES + PRIVATE_RPC_URL
# Never place key values in files; keys are read from environment only.

HERE="$(cd "$(dirname "$0")" && pwd)"
CHAIN_ID="2222"
MASTERCHEF="0x85602B00C9bd973B1Afb66EC140A62480CF812d3"
USDC="0xfA9343C3897324496A05fC75abeD6bAC29f8A40f"
PAIR="0x7a08708E06A118F2B22C9000A990155bdEdC31d1"
CMD="${1:-simulate}"
STAGE="${2:-}"
FLAG="${3:-}"

usage() { echo "Usage: $0 [status|simulate|stage <1..3>] [--broadcast]"; }
[[ "$CMD" == "--help" || "$CMD" == "-h" ]] && { usage; exit 0; }
[[ -n "${RPC_URL:-}" ]] || { echo "ABORT: RPC_URL env not set" >&2; exit 2; }
RPC_CHAIN="$(cast chain-id --rpc-url "$RPC_URL")"
[[ "$RPC_CHAIN" == "$CHAIN_ID" ]] || { echo "ABORT: RPC_URL chain id $RPC_CHAIN != $CHAIN_ID" >&2; exit 3; }

preflight() {
  local code hash mcbal pairbal ts
  code="$(cast code "$MASTERCHEF" --rpc-url "$RPC_URL")"
  hash="$(cast keccak "$code")"
  [[ "$hash" == "0xc9657bd58af8fba5c3419c7f3d663968e67ddfcb68041a781b0281651c94a802" ]] || { echo "ABORT: MasterChef bytecode hash changed: $hash" >&2; exit 4; }
  mcbal="$(cast call "$USDC" 'balanceOf(address)(uint256)' "$MASTERCHEF" --rpc-url "$RPC_URL" | awk '{print $1}')"
  pairbal="$(cast call "$USDC" 'balanceOf(address)(uint256)' "$PAIR" --rpc-url "$RPC_URL" | awk '{print $1}')"
  ts="$(cast block latest --rpc-url "$RPC_URL" | awk '/^timestamp/{print $2}')"
  echo "chain=2222 mc_codehash=$hash mc_multiusdc_units=$mcbal pair_multiusdc_units=$pairbal latest_ts=$ts"
  [[ "$mcbal" -gt 0 ]] || { echo "ABORT: MasterChef USDC balance is zero" >&2; exit 4; }
  [[ "$pairbal" -gt 14621072657 ]] || { echo "ABORT: Equilibre pair USDC liquidity below DEPOSIT_A" >&2; exit 4; }
  echo "NOTE: MultiUSDC is depegged (~\$0.0185/unit); realizable value is <\$2. NOT a viable GO."
}

if [[ "$CMD" == "status" ]]; then preflight; echo "status only; no tx built or broadcast"; exit 0; fi

if [[ "$CMD" == "simulate" ]]; then
  preflight
  echo "DRY-RUN fork simulation (no broadcast, no key needed)"
  (cd "$HERE" && DRY_RUN=1 RPC_URL="$RPC_URL" forge script script/Execute.s.sol --tc ExecuteCatsApes -vv)
  exit 0
fi

if [[ "$CMD" != "stage" || -z "$STAGE" ]]; then usage; exit 2; fi
[[ "$STAGE" =~ ^[1-3]$ ]] || { echo "ABORT: STAGE must be 1..3" >&2; exit 2; }
[[ -n "${PRIVATE_KEY:-}" ]] || { echo "ABORT: PRIVATE_KEY env not set" >&2; exit 5; }
SENDER="$(cast wallet address --private-key "$PRIVATE_KEY")"
preflight
echo "stage=$STAGE sender=$SENDER dry_run=$([[ "$FLAG" == "--broadcast" ]] && echo false || echo true)"
if [[ "$FLAG" == "--broadcast" ]]; then
  [[ "${CONFIRM_BROADCAST:-}" == "YES" ]] || { echo "ABORT: --broadcast requires CONFIRM_BROADCAST=YES" >&2; exit 7; }
  [[ -n "${PRIVATE_RPC_URL:-}" ]] || { echo "ABORT: --broadcast requires PRIVATE_RPC_URL (private/validator route)" >&2; exit 8; }
  PRIV_CHAIN="$(cast chain-id --rpc-url "$PRIVATE_RPC_URL")"
  [[ "$PRIV_CHAIN" == "$CHAIN_ID" ]] || { echo "ABORT: PRIVATE_RPC_URL chain id $PRIV_CHAIN != $CHAIN_ID" >&2; exit 3; }
  echo "BROADCAST stage $STAGE via private RPC..."
  (cd "$HERE" && DRY_RUN=0 STAGE="$STAGE" PRIVATE_KEY="$PRIVATE_KEY" RPC_URL="$PRIVATE_RPC_URL" forge script script/Execute.s.sol --tc ExecuteCatsApes --rpc-url "$PRIVATE_RPC_URL" --broadcast -vv)
else
  echo "DRY-RUN stage $STAGE simulation only (use --broadcast + CONFIRM_BROADCAST=YES to send)"
  (cd "$HERE" && DRY_RUN=0 STAGE="$STAGE" PRIVATE_KEY="$PRIVATE_KEY" RPC_URL="$RPC_URL" forge script script/Execute.s.sol --tc ExecuteCatsApes --rpc-url "$RPC_URL" -vv)
fi
