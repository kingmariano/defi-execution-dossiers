#!/usr/bin/env bash
# EX-391 OpenLedger Staking replay - guarded wrapper. VERDICT: NO-GO (recipient/manager signature gate).
# Default is read-only preflight; no key required. Never prints secrets.
set -euo pipefail
cd "$(dirname "$0")"
RPC="${RPC_URL:-https://mainnet.gateway.tenderly.co}"
export FOUNDRY_OUT="${FOUNDRY_OUT:-/tmp/ex391_out}"
export FOUNDRY_CACHE_PATH="${FOUNDRY_CACHE_PATH:-/tmp/ex391_cache}"
export FOUNDRY_BROADCAST="${FOUNDRY_BROADCAST:-/tmp/ex391_broadcast}"
STAKING=0x339c888C71605937661F58F6115B693f6a62057D
BANK=0xd12A277f2F0f66d187F6cEaf32654bBBeFFdb143
OPEN=0xA227Cc36938f0c9E09CE0e64dfab226cad739447
MODE="${1:---dry-run}"

preflight() {
  echo "== EX-391 OpenLedger Staking replay preflight (read-only) =="
  local chain head ts now age
  chain=$(cast chain-id --rpc-url "$RPC")
  [ "$chain" = "1" ] || { echo "ABORT: chain id $chain != 1" >&2; exit 1; }
  head=$(cast block-number --rpc-url "$RPC")
  ts=$(cast block "$head" --field timestamp --rpc-url "$RPC")
  now=$(date +%s); age=$((now-ts))
  echo "chain_id=1 head=$head timestamp=$ts age_s=$age"
  [ "$age" -lt 600 ] || echo "WARN: RPC head older than 600s (public archive lag); not blocking read-only preflight"
  local code
  code=$(cast keccak "$(cast code "$STAKING" --rpc-url "$RPC")")
  echo "staking_p1_codehash=$code nextStakeId=$(cast call "$STAKING" 'nextStakeId()(uint256)' --rpc-url "$RPC" | awk '{print $1}')"
  echo "bank_OPEN=$(cast call "$OPEN" 'balanceOf(address)(uint256)' "$BANK" --rpc-url "$RPC" | awk '{print $1}')"
  echo "config1_isPublic=$(cast call "$STAKING" 'configs(uint256)(address,address,address,uint256,uint256,uint256,uint256,uint256,bool,bool,bool)' 1 --rpc-url "$RPC" | sed -n '11p')"
  echo "NO-GO GATE: requestUnstakeWithCommitment binds msg.sender as signed recipient; external attacker cannot use historical permits."
}

case "$MODE" in
  --dry-run)
    preflight
    echo "[dry-run] Solidity preflight simulation"
    forge script script/Preflight.s.sol:Preflight --rpc-url "$RPC" -vv
    echo "NO-GO package ready; default dry-run complete. No tx signed/broadcast."
    ;;
  --simulate)
    preflight
    echo "[simulate] fork proof recipient-only replay (local state simulation, no broadcast)"
    PHASE=simulate forge script script/Replay.s.sol:ReplayScript --rpc-url "$RPC" -vv
    ;;
  --broadcast)
    echo "Use submit.sh --broadcast only if you are the signed permit recipient; see README." >&2
    exit 2
    ;;
  *)
    echo "usage: $0 [--dry-run|--simulate]" >&2
    exit 2
    ;;
esac
