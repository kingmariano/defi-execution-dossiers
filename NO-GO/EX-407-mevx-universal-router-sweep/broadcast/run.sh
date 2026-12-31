#!/usr/bin/env bash
# EX-407 guarded wrapper — default is DRY-RUN. No transaction is signed/sent unless
# --broadcast AND CONFIRM_BROADCAST=YES_BROADCAST_EX407 are both supplied.
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"; FORK_SIM=0
usage() {
  cat <<'USAGE'
Usage: ./run.sh [--dry-run | --broadcast] [--fork-sim]
Env: RPC_URL (Base mainnet RPC, chain id 8453), PRIVATE_KEY (required only for broadcast/sender simulation; read in script from env, never stored),
     CONFIRM_BROADCAST=YES_BROADCAST_EX407 (mandatory with --broadcast), FORK_URL (optional for --fork-sim; default public Base RPC).
Default dry-run is read-only preflight (no key) or forge-script simulation without --broadcast when PRIVATE_KEY is set.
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
  echo "Running local fork simulation (no signing/broadcast; pins Base block 77108343)"
  forge test -vv
  exit $?
fi

: "${RPC_URL:?ABORT: export RPC_URL (Base mainnet; no keys stored in package)}"
CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL" 2>/dev/null || true)"
[ "$CHAIN_ID" = "8453" ] || { echo "ABORT: chain-id is '$CHAIN_ID', expected 8453 (Base mainnet)" >&2; exit 1; }
R1=0x0A0E330AA98C3f45fE33e4d867766d6fE229a8f4
R2=0x005E39c83E31353C5ADA724BFE6659fD63B78ccf
R3=0x867d133E6E435FE1c7A3D79A2460BDc0af7d56bC
R4=0xC4EfB1F5baB8E20779DD09e725FbD35eb838a740
TOTAL=0
echo "Preflight: Base chain id 8453; target balances at latest:"
for a in "$R1" "$R2" "$R3" "$R4"; do
  B="$(cast balance --rpc-url "$RPC_URL" "$a")"
  echo "  $a = $B wei"
  TOTAL=$((TOTAL + B))
done
echo "  total = $TOTAL wei (pinned expected 1267137709898065 wei)"
[ "$TOTAL" -gt 0 ] || { echo "ABORT: all four target balances are zero (already swept)" >&2; exit 1; }
[ "$TOTAL" -ge 1267137709898065 ] || { echo "ABORT: total balance below pinned expected; sweep already partially done or state changed" >&2; exit 1; }

if [ "$MODE" = "dry-run" ]; then
  if [ -n "${PRIVATE_KEY:-}" ]; then
    echo "DRY-RUN: forge script simulation without --broadcast (no transaction sent)"
    EX407_PREFLIGHT_ONLY=0 forge script script/Ex407Sweep.s.sol:Ex407Sweep --rpc-url "$RPC_URL" -vvvv
  else
    echo "DRY-RUN: PRIVATE_KEY not set -> read-only preflight-only simulation (no signing)"
    EX407_PREFLIGHT_ONLY=1 forge script script/Ex407Sweep.s.sol:Ex407Sweep --rpc-url "$RPC_URL" -vvvv
  fi
else
  if [ "${CONFIRM_BROADCAST:-}" != "YES_BROADCAST_EX407" ]; then
    echo "ABORT: set CONFIRM_BROADCAST=YES_BROADCAST_EX407 only when you intend to broadcast" >&2; exit 1
  fi
  : "${PRIVATE_KEY:?ABORT: export PRIVATE_KEY locally (never write it to disk)}"
  echo "BROADCASTING via RPC_URL"
  EX407_PREFLIGHT_ONLY=0 forge script script/Ex407Sweep.s.sol:Ex407Sweep --rpc-url "$RPC_URL" --broadcast -vvvv
fi
