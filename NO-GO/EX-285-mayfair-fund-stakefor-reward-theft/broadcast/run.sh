#!/usr/bin/env bash
# EX-285 Mayfair Fund guarded runner. DEFAULT = DRY-RUN (preflight + fork reproduction).
# VERDICT: NO-GO — MAY has no permissionless acquisition and no exit liquidity at pin.
# Broadcast is audit-only and requires explicit CONFIRM_BROADCAST=YES_EX285_ARB + env PRIVATE_KEY.
set -euo pipefail
cd "$(dirname "$0")"
ACTION="${1:-dry-run}"; shift || true
BROADCAST=0
for a in "$@"; do case "$a" in --broadcast) BROADCAST=1;; --dry-run) BROADCAST=0;; -h|--help) echo "usage: RPC_URL=... ./run.sh [dry-run|exploit|exit] [--broadcast]"; exit 0;; *) echo "ABORT: unknown arg $a" >&2; exit 2;; esac; done
RPC_URL="${RPC_URL:-${PRIVATE_RPC_URL:-}}"
[ -n "$RPC_URL" ] || { echo "ABORT: export RPC_URL (Arbitrum One RPC)" >&2; exit 1; }
export FOUNDRY_OUT="${FOUNDRY_OUT:-/tmp/ex285_out}"
export FOUNDRY_BROADCAST="${FOUNDRY_BROADCAST:-/tmp/ex285_broadcast}"
export FOUNDRY_CACHE_PATH="${FOUNDRY_CACHE_PATH:-/tmp/ex285_cache}"
MAY=0xF9DF075716B2D9B95616341DC6bC64c85e56645c; OLD=0x5F54638dade598B9c478EcaB330C3E62861d00C1; POOL=0xC4cB50b2Ad4bEbB59d7ebe3cbEA9a747725c613C
preflight() {
  local chain; chain=$(cast chain-id --rpc-url "$RPC_URL")
  [ "$chain" = "42161" ] || { echo "ABORT: chain id $chain != 42161" >&2; exit 1; }
  local kh; kh=$(cast keccak "$(cast code "$OLD" --rpc-url "$RPC_URL")" 2>/dev/null || true)
  [ "${kh,,}" = "0x4eda7a99effefa862771ad2016c6a1f224db031462b2cf0ecb1f03d9ab16a6d3" ] || { echo "ABORT: Staking codehash changed ($kh)" >&2; exit 1; }
  [ "$(cast call "$OLD" 'paused()(bool)' --rpc-url "$RPC_URL" | awk '{print $1}')" = "false" ] || { echo "ABORT: Staking paused" >&2; exit 1; }
  local bal rpt liq; bal=$(cast call "$MAY" 'balanceOf(address)(uint256)' "$OLD" --rpc-url "$RPC_URL" | awk '{print $1}')
  rpt=$(cast call "$OLD" 'rewardPerToken(uint256)(uint256)' 0 --rpc-url "$RPC_URL" | awk '{print $1}')
  liq=$(cast call "$POOL" 'liquidity()(uint128)' --rpc-url "$RPC_URL" | awk '{print $1}')
  [ "$bal" != "0" ] && [ "$rpt" != "0" ] || { echo "ABORT: old staking reward reserve/rate zero (already drained or fixed)" >&2; exit 1; }
  [ "$liq" = "0" ] || { echo "ABORT: MAY UniV3 pool liquidity changed from 0 — re-evaluate verdict/economics before proceeding" >&2; exit 1; }
  echo "Preflight OK chain=42161 oldStakingMAY=$bal rewardPerToken=$rpt MAY_uniV3_liquidity=0 (NO-GO economics signal: no exit)"
}
if [ "$ACTION" = "dry-run" ]; then
  preflight
  echo "[dry-run] local fork reproduction at pinned block ${PIN_BLOCK:-537908700} (funding via test-only holder prank)"
  forge test --fork-url "$RPC_URL" --fork-block-number "${PIN_BLOCK:-537908700}" --match-path test/DryRun.t.sol -vv
  echo "DRY-RUN complete. No transaction was signed or broadcast."
  exit 0
fi
preflight
case "$ACTION" in
  exploit) SIG="runExploit()" ;;
  exit) SIG="runExit()"; : "${FRESH_HELPER:?set FRESH_HELPER}" ;;
  *) echo "ABORT: action must dry-run|exploit|exit" >&2; exit 2 ;;
esac
if [ "$BROADCAST" != "1" ]; then
  echo "[simulation only] action=$ACTION; add --broadcast with CONFIRM_BROADCAST=YES_EX285_ARB and PRIVATE_KEY"
  forge script script/MayfairExecute.s.sol:MayfairExecute --rpc-url "$RPC_URL" --sig "$SIG" -vvvv
  echo "SIMULATION complete. No transaction broadcast."
  exit 0
fi
[ "${CONFIRM_BROADCAST:-}" = "YES_EX285_ARB" ] || { echo "ABORT: broadcast requires CONFIRM_BROADCAST=YES_EX285_ARB" >&2; exit 1; }
[ -n "${PRIVATE_KEY:-}" ] || { echo "ABORT: export PRIVATE_KEY from env only" >&2; exit 1; }
echo "[LIVE] action=$ACTION; NOTE: NO-GO verdict; script aborts unless operator already owns MAY privately"
forge script script/MayfairExecute.s.sol:MayfairExecute --rpc-url "$RPC_URL" --sig "$SIG" --broadcast -vvv
