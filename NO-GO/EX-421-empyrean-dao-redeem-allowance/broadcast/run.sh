#!/usr/bin/env bash
# EX-421 Empyrean DAO (Aurora chainId 1313161554) guarded runner.
# DEFAULT IS DRY-RUN / PREFLIGHT ONLY: no transaction is signed or broadcast.
# Broadcast requires --broadcast AND CONFIRM_BROADCAST=YES_BROADCAST_EX421 AND PRIVATE_KEY env.
# Env names only: RPC_URL, PRIVATE_KEY (broadcast only), SENDER (optional dry-run), CONFIRM_BROADCAST.
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"
FORK_SIM=0
for arg in "$@"; do
  case "$arg" in
    --dry-run) MODE="dry-run" ;;
    --broadcast) MODE="broadcast" ;;
    --fork-sim) FORK_SIM=1 ;;
    --help|-h) echo "Usage: ./run.sh [--dry-run|--broadcast] [--fork-sim]"; exit 0 ;;
    *) echo "ABORT: unknown argument $arg" >&2; exit 2 ;;
  esac
done

RPC_URL="${RPC_URL:-https://mainnet.aurora.dev}"
case "$RPC_URL" in
  *dkey=*|*apikey=*|*api_key=*|*"/v2/"*|*quicknode.pro*|*infura.io/v3/*)
    echo "ABORT: key-bearing RPC URL refused; use keyless RPC_URL or env indirection" >&2; exit 7 ;;
esac
CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL" 2>/dev/null || true)"
if [ "$CHAIN_ID" != "1313161554" ]; then
  echo "ABORT: chain-id is '$CHAIN_ID', expected 1313161554 (Aurora)" >&2; exit 1
fi

RD4=0x134DADF075cB331f22934D318D5D463C9c0Fb932
USDC=0xB12BFcA5A55806AaF64E99521918A4bf0fC40802
DEPLOYER=0xD6b8CB253FD756c9f8570b07867968E336D39619
[ "$(cast code "$RD4" --rpc-url "$RPC_URL" | cast keccak)" = "0xdf081dfc6c8c15eb213c0074c3945969cf3a70b4c20a044800e68acde830c7a6" ] || { echo "ABORT: RD4 codehash changed" >&2; exit 4; }
BAL="$(cast call "$USDC" 'balanceOf(address)(uint256)' "$DEPLOYER" --rpc-url "$RPC_URL" | awk '{print $1}')"
ALLOW="$(cast call "$USDC" 'allowance(address,address)(uint256)' "$DEPLOYER" "$RD4" --rpc-url "$RPC_URL" | awk '{print $1}')"
echo "preflight: chain=$CHAIN_ID deployer_usdc_raw=$BAL allowance_raw=$ALLOW"
[ "$BAL" = "69978" ] || { echo "ABORT: deployer USDC balance $BAL != 69978 (already drained or changed)" >&2; exit 5; }
[ "$ALLOW" -ge 69978 ] || { echo "ABORT: allowance $ALLOW < 69978" >&2; exit 6; }

if [ "$FORK_SIM" = "1" ]; then
  echo "FORK SIMULATION at pin 231435955 (local anvil fork via forge test; no broadcast)"
  forge test --fork-url "$RPC_URL" --fork-block-number 231435955 -vv
  exit $?
fi

if [ "$MODE" = "dry-run" ]; then
  echo "DRY-RUN: preflight-only forge script (no key needed, no tx signed/sent)"
  export RPC_URL EX421_PREFLIGHT_ONLY=1
  exec forge script script/Ex421Redeem.s.sol:Ex421Redeem --rpc-url "$RPC_URL" -vvvv
fi

# broadcast mode: explicit env gates
if [ "${CONFIRM_BROADCAST:-}" != "YES_BROADCAST_EX421" ]; then
  echo "ABORT: broadcast requires CONFIRM_BROADCAST=YES_BROADCAST_EX421" >&2; exit 1
fi
if [ -z "${PRIVATE_KEY:-}" ]; then
  echo "ABORT: PRIVATE_KEY env required for broadcast (never store in files)" >&2; exit 2
fi
SENDER="$(cast wallet address --private-key "$PRIVATE_KEY")"
USDC_BAL="$(cast call "$USDC" 'balanceOf(address)(uint256)' "$SENDER" --rpc-url "$RPC_URL" | awk '{print $1}')"
ETH_BAL="$(cast balance --rpc-url "$RPC_URL" "$SENDER" | awk '{print $1}')"
echo "BROADCAST ENABLED: chain=$CHAIN_ID sender=$SENDER usdc_raw=$USDC_BAL wei=$ETH_BAL"
python3 - "$USDC_BAL" "$ETH_BAL" <<'PY' || exit 1
import sys
u=int(sys.argv[1]); e=int(sys.argv[2])
if u < 4: raise SystemExit("ABORT: sender needs >=4 raw USDC.e")
if e < 10**13: raise SystemExit("ABORT: sender ETH gas balance < 0.00001 ETH")
PY
export RPC_URL EX421_PREFLIGHT_ONLY=0
exec forge script script/Ex421Redeem.s.sol:Ex421Redeem --rpc-url "$RPC_URL" --broadcast --slow -vvvv
