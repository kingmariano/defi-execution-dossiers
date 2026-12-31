#!/usr/bin/env bash
# EX-431 WagmiDAO redeem-ratio arbitrage (Harmony One) — guarded runner.
# Default is READ-ONLY dry-run (local fork test). Broadcast requires --broadcast,
# CONFIRM_BROADCAST=YES, PRIVATE_KEY and RPC_URL_HARMONY in env. Never prints keys.
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"
while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) MODE="dry-run" ;;
    --broadcast) MODE="broadcast" ;;
    *) echo "unknown argument: $1" >&2; exit 2 ;;
  esac
  shift
done

export RPC_URL_HARMONY="${RPC_URL_HARMONY:-https://api.harmony.one}"

if [ "$MODE" = "broadcast" ]; then
  if [ "${CONFIRM_BROADCAST:-NO}" != "YES" ]; then
    echo "REFUSING: broadcast requires CONFIRM_BROADCAST=YES (package is NO-GO: Harmony halted, <\$5)" >&2
    exit 2
  fi
  if [ -z "${PRIVATE_KEY:-}" ]; then
    echo "REFUSING: PRIVATE_KEY env is required for broadcast" >&2
    exit 2
  fi
  # Hard guard: Harmony One halted at block 93624315 (2026-09-10). Refuse while no new blocks.
  LATEST="$(cast block-number --rpc-url "$RPC_URL_HARMONY")"
  if [ "$LATEST" -le 93624315 ]; then
    echo "REFUSING: Harmony latest block is $LATEST (halted at 93624315). No transaction can be mined." >&2
    exit 3
  fi
  exec forge script script/WagmiRedeem.s.sol:WagmiRedeem \
    --rpc-url "$RPC_URL_HARMONY" --broadcast -vv
else
  # Fork test at pinned final block 93624315; read-only, funds modeled with vm.deal.
  exec forge test --match-path test/WagmiRedeemFork.t.sol -vv
fi
