#!/usr/bin/env bash
# EX-422 Fortress sFUSD residual (Avalanche C-Chain 43114) guarded runner.
# DEFAULT IS DRY-RUN / PREFLIGHT ONLY: no tx signed/sent.
# Broadcast requires --broadcast AND CONFIRM_BROADCAST=YES_BROADCAST_EX422 AND PRIVATE_KEY env.
# Stages: burn (T0: swap+approve+mint+burnToRedeem) -> wait 2,592,000s -> claim (claim USDC.e).
# Env names only: RPC_URL, EX422_STAGE=burn|claim, EX422_AVAX_IN, SENDER, PRIVATE_KEY, CONFIRM_BROADCAST.
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"; FORK_SIM=0; STAGE="${EX422_STAGE:-burn}"
while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) MODE="dry-run" ;;
    --broadcast) MODE="broadcast" ;;
    --fork-sim) FORK_SIM=1 ;;
    --stage) shift; STAGE="${1:-}" ;;
    --help|-h) echo "Usage: ./run.sh [--dry-run|--broadcast] [--stage burn|claim] [--fork-sim]"; exit 0 ;;
    *) echo "ABORT: unknown argument $1" >&2; exit 2 ;;
  esac
  shift
done
case "$STAGE" in burn|claim) ;; *) echo "ABORT: EX422_STAGE must be burn or claim" >&2; exit 2;; esac

RPC_URL="${RPC_URL:-https://api.avax.network/ext/bc/C/rpc}"
case "$RPC_URL" in
  *dkey=*|*apikey=*|*api_key=*|*"/v2/"*|*quicknode.pro*|*infura.io/v3/*)
    echo "ABORT: key-bearing RPC URL refused; use keyless RPC_URL or env indirection" >&2; exit 7 ;;
esac
CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL" 2>/dev/null || true)"
if [ "$CHAIN_ID" != "43114" ]; then
  echo "ABORT: chain-id is '$CHAIN_ID', expected 43114 (Avalanche C-Chain)" >&2; exit 1
fi

SFUSD=0x85a0A3A7A475A76c7116B30e85Af01E58a20f41D
USDCE=0xA7D7079b0FEaD91F3e65f86E8915Cb59c1a4C664
[ "$(cast code "$SFUSD" --rpc-url "$RPC_URL" | cast keccak)" = "0xf8d25c25025b1bef96087102b7f326cec73fe66c61202638034d92052ed097b6" ] || { echo "ABORT: sFUSD codehash changed" >&2; exit 4; }
BAL="$(cast call "$USDCE" 'balanceOf(address)(uint256)' "$SFUSD" --rpc-url "$RPC_URL" | awk '{print $1}')"
DELAY="$(cast call "$SFUSD" 'claimDelay()(uint256)' --rpc-url "$RPC_URL" | awk '{print $1}')"
FEE="$(cast call "$SFUSD" 'redemptionFee()(uint256)' --rpc-url "$RPC_URL" | awk '{print $1}')"
OWNER="$(cast call "$SFUSD" 'owner()(address)' --rpc-url "$RPC_URL" | awk '{print $1}')"
echo "preflight: chain=$CHAIN_ID stage=$STAGE sFUSD_USDCe_raw=$BAL claimDelay=$DELAY fee=$FEE owner=$OWNER"
[ "$DELAY" = "2592000" ] || { echo "ABORT: claimDelay $DELAY != 2592000" >&2; exit 5; }
[ "$FEE" = "10" ] || { echo "ABORT: redemptionFee $FEE != 10" >&2; exit 5; }
[ "$OWNER" = "0x57E04786E231Af3343562C062E0d058F25daCE9E" ] || { echo "ABORT: owner changed ($OWNER)" >&2; exit 5; }
if [ "$STAGE" = "burn" ]; then
  [ "$BAL" = "101194" ] || { echo "ABORT: sFUSD USDC.e balance $BAL != 101194 (already drained)" >&2; exit 5; }
fi
if [ "$STAGE" = "claim" ]; then
  [ "$BAL" -ge 101194 ] || { echo "ABORT: sFUSD USDC.e balance $BAL < 101194 (owner withdrew/claim consumed)" >&2; exit 5; }
fi

if [ "$FORK_SIM" = "1" ]; then
  echo "FORK SIMULATION at pin 104491104 (no broadcast)"
  forge test --fork-url "$RPC_URL" --fork-block-number 104491104 -vv
  exit $?
fi

if [ "$MODE" = "dry-run" ]; then
  echo "DRY-RUN: preflight-only forge script (no key needed, no tx signed/sent)"
  export RPC_URL EX422_STAGE="$STAGE" EX422_PREFLIGHT_ONLY=1
  exec forge script script/Ex422ResidualRedeem.s.sol:Ex422ResidualRedeem --rpc-url "$RPC_URL" -vvvv
fi

if [ "${CONFIRM_BROADCAST:-}" != "YES_BROADCAST_EX422" ]; then
  echo "ABORT: broadcast requires CONFIRM_BROADCAST=YES_BROADCAST_EX422" >&2; exit 1
fi
if [ -z "${PRIVATE_KEY:-}" ]; then
  echo "ABORT: PRIVATE_KEY env required for broadcast (never store in files)" >&2; exit 2
fi
SENDER="$(cast wallet address --private-key "$PRIVATE_KEY")"
AVAX_BAL="$(cast balance --rpc-url "$RPC_URL" "$SENDER" | awk '{print $1}')"
echo "BROADCAST ENABLED: chain=$CHAIN_ID stage=$STAGE sender=$SENDER avax_wei=$AVAX_BAL"
if [ "$STAGE" = "burn" ]; then
  python3 - "$AVAX_BAL" "${EX422_AVAX_IN:-1040093555581}" <<'PY' || exit 1
import sys
bal=int(sys.argv[1]); need=int(sys.argv[2])
if bal < need + 12_000_000_000_000_000:  # need swap + ~0.012 AVAX gas buffer
    raise SystemExit(f"ABORT: sender AVAX {bal} < swap {need} + 0.012 AVAX gas")
PY
else
  python3 - "$AVAX_BAL" <<'PY' || exit 1
import sys
bal=int(sys.argv[1])
if bal < 2_000_000_000_000_000:
    raise SystemExit(f"ABORT: sender AVAX {bal} < 0.002 AVAX claim gas")
PY
fi
export RPC_URL EX422_STAGE="$STAGE" EX422_PREFLIGHT_ONLY=0
exec forge script script/Ex422ResidualRedeem.s.sol:Ex422ResidualRedeem --rpc-url "$RPC_URL" --broadcast --slow -vvvv
