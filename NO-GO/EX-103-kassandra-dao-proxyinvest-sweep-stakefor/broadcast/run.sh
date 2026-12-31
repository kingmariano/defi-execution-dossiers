#!/usr/bin/env bash
# EX-103 guarded execution wrapper — default DRY-RUN; no transaction is signed/sent unless
# --broadcast AND CONFIRM_BROADCAST=YES_BROADCAST_EX103 are both supplied.
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"; FORK_SIM=0
usage() {
  cat <<'USAGE'
Usage: ./run.sh [--dry-run | --broadcast] [--fork-sim]
Env: RPC_URL (required; chain id 137/42161/43114), PRIVATE_KEY (required for broadcast; optional for dry-run),
     EX103_TOKEN_OUT (optional token address; defaults: Polygon WETH, Arbitrum GMX, Avalanche WETH.e),
     CONFIRM_BROADCAST=YES_BROADCAST_EX103 (mandatory with --broadcast),
     POLYGON_RPC / ARBITRUM_RPC / AVALANCHE_RPC (optional for --fork-sim).
Default dry-run performs read-only preflight and forge-script simulation without --broadcast.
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

if [ "$FORK_SIM" = "1" ]; then
  echo "Running local fork simulation (no signing/broadcast)"
  POLYGON_RPC="${POLYGON_RPC:-https://polygon.drpc.org}" \
  ARBITRUM_RPC="${ARBITRUM_RPC:-https://arbitrum.drpc.org}" \
  AVALANCHE_RPC="${AVALANCHE_RPC:-https://api.avax.network/ext/bc/C/rpc}" \
  forge test --match-contract Ex103ForkTest -vv
  exit $?
fi

: "${RPC_URL:?ABORT: export RPC_URL (Polygon/Arbitrum/Avalanche RPC; no keys are stored in this package)}"
CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL" 2>/dev/null || true)"
case "$CHAIN_ID" in
  137) PROXY=0x77F18A3963796Dd252EbEF15C9eadfE229c7c89a; DEF_TOKEN=0x7ceB23fD6bC0adD59E62ac25578270cFf1b9f619; NAME=Polygon ;;
  42161) PROXY=0x77F18A3963796Dd252EbEF15C9eadfE229c7c89a; DEF_TOKEN=0xfc5A1A6EB076a2C7aD06eD22C90d7E710E35ad0a; NAME=Arbitrum ;;
  43114) PROXY=0xaE107b47f1565b8EF0c537E4322866d42095051a; DEF_TOKEN=0x49D5c2BdFfac6CE2BFdB6640F4F80f226bc10bAB; NAME=Avalanche ;;
  *) echo "ABORT: chain-id '$CHAIN_ID' not supported (expected 137, 42161, 43114)" >&2; exit 1 ;;
esac
TOKEN="${EX103_TOKEN_OUT:-$DEF_TOKEN}"
echo "Preflight: $NAME (chain $CHAIN_ID) ProxyInvest=$PROXY tokenOut=$TOKEN"
BAL="$(cast call --rpc-url "$RPC_URL" "$TOKEN" 'balanceOf(address)(uint256)' "$PROXY" | awk '{print $1}')"
echo "  ProxyInvest residual balance: $BAL"
if [ "$BAL" = "0" ]; then echo "ABORT: residual balance is zero (already swept)" >&2; exit 1; fi

if [ "$MODE" = "dry-run" ]; then
  if [ -n "${PRIVATE_KEY:-}" ]; then
    echo "DRY-RUN: forge script simulation without --broadcast; no transaction will be sent"
    EX103_PREFLIGHT_ONLY=0 EX103_TOKEN_OUT="$TOKEN" forge script script/Ex103Sweep.s.sol:Ex103Sweep --rpc-url "$RPC_URL" -vvvv
  else
    echo "DRY-RUN: PRIVATE_KEY not set -> read-only preflight-only forge script (no signing)"
    EX103_PREFLIGHT_ONLY=1 EX103_TOKEN_OUT="$TOKEN" forge script script/Ex103Sweep.s.sol:Ex103Sweep --rpc-url "$RPC_URL" -vvvv
  fi
  exit 0
fi

if [ "${CONFIRM_BROADCAST:-}" != "YES_BROADCAST_EX103" ]; then
  echo "ABORT: broadcast requires CONFIRM_BROADCAST=YES_BROADCAST_EX103" >&2; exit 1
fi
: "${PRIVATE_KEY:?ABORT: export PRIVATE_KEY locally for broadcast (never put it in a file)}"
SENDER="$(cast wallet address --private-key "$PRIVATE_KEY")"
NBAL="$(cast balance --rpc-url "$RPC_URL" "$SENDER" 2>/dev/null | awk '{print $1}')"
if [ "$NBAL" = "0" ]; then echo "ABORT: sender $SENDER has zero native gas balance" >&2; exit 1; fi
echo "BROADCAST ENABLED: chain=$CHAIN_ID tokenOut=$TOKEN sender=$SENDER; submitting via RPC_URL"
EX103_PREFLIGHT_ONLY=0 EX103_TOKEN_OUT="$TOKEN" forge script script/Ex103Sweep.s.sol:Ex103Sweep --rpc-url "$RPC_URL" --broadcast --slow -vvvv
