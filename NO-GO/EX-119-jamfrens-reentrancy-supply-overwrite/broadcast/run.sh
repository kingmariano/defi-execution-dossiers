#!/usr/bin/env bash
# EX-119 guarded wrapper. Default is DRY-RUN: no key is read and no transaction is signed or sent.
# Broadcast requires --broadcast AND CONFIRM_BROADCAST=YES_BROADCAST_EX119 AND EX119_UNDERSTAND_NO_GO=YES.
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"
FORK_SIM=0

usage() {
  cat <<'USAGE'
Usage: ./run.sh [--dry-run | --broadcast] [--fork-sim]
Env:
  RPC_URL (required; chain id must be 137 / Polygon PoS)
  POLYGON_RPC_URL (optional for --fork-sim; archive RPC, e.g. https://polygon.drpc.org)
  PRIVATE_KEY (required only for --broadcast; optional for forge-script dry-run; NEVER put in a file)
  CONFIRM_BROADCAST=YES_BROADCAST_EX119 (required only for --broadcast)
  EX119_UNDERSTAND_NO_GO=YES (required only for --broadcast; EX-119 is NO-GO, net < $5)
  EX119_CAPITAL_WEI (default 23000000000000000000 = 23 POL; guarded range 22.75..30 POL)
USAGE
}

while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) MODE="dry-run" ;;
    --broadcast) MODE="broadcast" ;;
    --fork-sim) FORK_SIM=1 ;;
    --help|-h) usage; exit 0 ;;
    *) echo "ABORT: unknown argument $1" >&2; usage >&2; exit 2 ;;
  esac
  shift
done

: "${RPC_URL:?ABORT: export RPC_URL (Polygon PoS RPC; no keys are stored in this package)}"
CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL" 2>/dev/null || true)"
if [ "$CHAIN_ID" != "137" ]; then
  echo "ABORT: chain-id is '$CHAIN_ID', expected 137 (Polygon PoS)" >&2
  exit 1
fi

V1="0x3dbeA36CEd3cd155605b725faf7E3f66Dc5d6B2b"
BAL="$(cast balance --rpc-url "$RPC_URL" "$V1" --ether 2>/dev/null | awk '{print $1}')"
SUPPLY="$(cast call --rpc-url "$RPC_URL" "$V1" 'sharesSupply(uint256)(uint256)' 29009 | awk '{print $1}')"
PRICE5="$(cast call --rpc-url "$RPC_URL" "$V1" 'getBuyPrice(uint256,uint256)(uint256)' 29009 5 | awk '{print $1}')"
PRICE6="$(cast call --rpc-url "$RPC_URL" "$V1" 'getBuyPrice(uint256,uint256)(uint256)' 29009 6 | awk '{print $1}')"
GASPRICE="$(cast gas-price --rpc-url "$RPC_URL" 2>/dev/null | awk '{print $1}')"

python3 - "$BAL" "$SUPPLY" "$PRICE5" "$PRICE6" "$GASPRICE" <<'PY' || exit 1
import sys
bal_eth=float(sys.argv[1]); supply=int(sys.argv[2]); p5=int(sys.argv[3]); p6=int(sys.argv[4]); gasprice=int(sys.argv[5])
print(f"Preflight: v1_balance={bal_eth:.8f} POL supply(29009)={supply} buy5={p5/1e18:.6f} buy6={p6/1e18:.6f} gas_price={gasprice/1e9:.1f} gwei")
if supply != 1:
    raise SystemExit("ABORT: creator 29009 sharesSupply != 1")
if p5 != 13750000000000000000 or p6 != 22750000000000000000:
    raise SystemExit("ABORT: curve prices changed")
if bal_eth * 1e18 < 7480000000000000000:
    raise SystemExit("ABORT: v1 balance below 7.48 POL")
# conservative gas estimate: deploy+attack ~1.80M gas
gas_pol=1800000*gasprice/1e18
net_pol=5.425-gas_pol
price_usd=0.05652
net_usd=net_pol*price_usd
print(f"Economics (live price ~${price_usd}/POL): pre-gas +5.425 POL; est gas {gas_pol:.4f} POL; net ~${net_usd:.3f} (< $5 => NO-GO)")
if net_pol <= 0:
    raise SystemExit("ABORT: exploit unprofitable at current gas price")
PY

if [ "$FORK_SIM" = "1" ]; then
  echo "Running local fork test at pinned block 99629073 default (override PIN_BLOCK; no broadcast, no key)"
  POLYGON_RPC_URL="${POLYGON_RPC_URL:-$RPC_URL}" forge test --match-contract Ex119ForkTest -vv
  exit $?
fi

if [ "$MODE" = "dry-run" ]; then
  if [ -n "${PRIVATE_KEY:-}" ]; then
    echo "DRY-RUN: forge script simulation without --broadcast (no tx sent)"
    EX119_PREFLIGHT_ONLY=0 forge script script/Ex119Jamfrens.s.sol:Ex119Jamfrens --rpc-url "$RPC_URL" -vvvv
  else
    echo "DRY-RUN: PRIVATE_KEY unset -> preflight-only script (read-only, no signing)"
    EX119_PREFLIGHT_ONLY=1 forge script script/Ex119Jamfrens.s.sol:Ex119Jamfrens --rpc-url "$RPC_URL" -vvvv
  fi
  exit 0
fi

# ---- broadcast gate ----
if [ "${CONFIRM_BROADCAST:-}" != "YES_BROADCAST_EX119" ]; then
  echo "ABORT: broadcast requires CONFIRM_BROADCAST=YES_BROADCAST_EX119" >&2; exit 1
fi
if [ "${EX119_UNDERSTAND_NO_GO:-}" != "YES" ]; then
  echo "ABORT: EX-119 is NO-GO (net ~\$0.28 < \$5). Set EX119_UNDERSTAND_NO_GO=YES only if you accept dust economics." >&2; exit 1
fi
: "${PRIVATE_KEY:?ABORT: export PRIVATE_KEY locally for broadcast (never put it in a file)}"
SENDER="$(cast wallet address --private-key "$PRIVATE_KEY")"
BAL_SENDER="$(cast balance --rpc-url "$RPC_URL" "$SENDER" 2>/dev/null | awk '{print $1}')"
python3 - "$BAL_SENDER" <<'PY' || exit 1
import sys
need=int(23.25*10**18)
bal=int(sys.argv[1])
if bal < need:
    raise SystemExit(f"ABORT: sender balance {bal} wei < required 23.25 POL ({need} wei) incl gas buffer")
PY
echo "BROADCAST ENABLED: chain=137 sender=$SENDER; submitting via RPC_URL (use private RPC/validator endpoint if available)"
EX119_PREFLIGHT_ONLY=0 EX119_CAPITAL_WEI="${EX119_CAPITAL_WEI:-23000000000000000000}" forge script script/Ex119Jamfrens.s.sol:Ex119Jamfrens --rpc-url "$RPC_URL" --broadcast --slow -vvvv
