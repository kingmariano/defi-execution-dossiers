#!/usr/bin/env bash
# EX-432 Warp t7 stale-excess-rebase (Polygon) — guarded runner.
# Default is READ-ONLY local fork test. Broadcast requires --broadcast,
# CONFIRM_BROADCAST=YES, PRIVATE_KEY and RPC_URL_POLYGON. Never prints keys.
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"
PHASE="test"
while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) MODE="dry-run" ;;
    --broadcast) MODE="broadcast" ;;
    --phase) shift; PHASE="${1:-}" ;;
    *) echo "unknown argument: $1" >&2; exit 2 ;;
  esac
  shift
done
export RPC_URL_POLYGON="${RPC_URL_POLYGON:-https://polygon.drpc.org}"
export FORK_BLOCK="${FORK_BLOCK:-99980754}"

if [ "$MODE" = "dry-run" ]; then
  case "$PHASE" in
    test)
      exec forge test --match-path test/WarpT7Fork.t.sol -vv
      ;;
    setup)
      SENDER="${SENDER:?set SENDER to a simulated sender address (may hold DAI in fork) for dry-run simulation}"
      exec forge script script/Setup.s.sol:Setup \
        --fork-url "$RPC_URL_POLYGON" --fork-block-number "$FORK_BLOCK" --sender "$SENDER" -vv
      ;;
    attack)
      echo "Attack dry-run requires a deployed+arrived attacker; use './run.sh --dry-run --phase test' for full two-phase fork proof, or './run.sh --broadcast --phase attack' after phase 1." >&2
      exit 2
      ;;
    *) echo "unknown phase: $PHASE (use test|setup|attack)" >&2; exit 2 ;;
  esac
fi

# Broadcast mode guards
if [ "${CONFIRM_BROADCAST:-NO}" != "YES" ]; then
  echo "REFUSING: broadcast requires CONFIRM_BROADCAST=YES" >&2
  exit 2
fi
if [ -z "${PRIVATE_KEY:-}" ]; then
  echo "REFUSING: PRIVATE_KEY env required for broadcast" >&2
  exit 2
fi
case "$PHASE" in
  setup)
    exec forge script script/Setup.s.sol:Setup --rpc-url "$RPC_URL_POLYGON" --broadcast -vv
    ;;
  attack)
    : "${ATTACKER_CONTRACT:?set ATTACKER_CONTRACT from phase-1 output}"
    exec forge script script/Attack.s.sol:Attack --rpc-url "$RPC_URL_POLYGON" --broadcast -vv
    ;;
  *) echo "broadcast requires --phase setup|attack" >&2; exit 2 ;;
esac
