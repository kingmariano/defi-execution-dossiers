#!/usr/bin/env bash
# EX-390 Arbius V6 zero-work emission farm - guarded wrapper (Arbitrum One, chain id 42161).
# Default: read-only preflight only. No key required. Never prints secrets.
set -euo pipefail
cd "$(dirname "$0")"
RPC="${RPC_URL:-https://arb1.arbitrum.io/rpc}"
MODE="${1:---dry-run}"
export FOUNDRY_OUT="${FOUNDRY_OUT:-/tmp/ex390_out}"
export FOUNDRY_CACHE_PATH="${FOUNDRY_CACHE_PATH:-/tmp/ex390_cache}"
export FOUNDRY_BROADCAST="${FOUNDRY_BROADCAST:-/tmp/ex390_broadcast}"

ENGINE=0x9b51Ef044d3486A1fB0A2D55A6e0CeeAdd323E66
IMPL=0x343a63593e4509e105ea0a1635f2ac5e865cc0bf
AIUS=0x4a24B101728e07A52053c13FB4dB2BcF490CAbc3
MCR=0x64Dd63B7e41D0DfD3B55fC9ae5990464a7890F9D

preflight() {
  echo "== EX-390 Arbius preflight (read-only) =="
  local chain head ts now age
  chain=$(cast chain-id --rpc-url "$RPC")
  [ "$chain" = "42161" ] || { echo "ABORT: chain id $chain != 42161" >&2; exit 1; }
  head=$(cast block-number --rpc-url "$RPC")
  ts=$(cast block "$head" --field timestamp --rpc-url "$RPC")
  now=$(date +%s); age=$((now - ts))
  echo "chain_id=$chain head=$head timestamp=$ts age_s=$age"
  [ "$age" -lt 600 ] || { echo "ABORT: RPC head stale (${age}s)" >&2; exit 1; }
  local eh ih
  eh=$(cast keccak "$(cast code "$ENGINE" --rpc-url "$RPC")")
  ih=$(cast keccak "$(cast code "$IMPL" --rpc-url "$RPC")")
  [ "$eh" = "0x4d9be648c5bf39973670d9f8b481d5d0b971e6a2db2deccc6b98cde21c5dd83e" ] || { echo "ABORT: engine proxy codehash changed" >&2; exit 1; }
  [ "$ih" = "0x17c0f848fab2eba033b6f803df9fc7cd820c9690d3653dab768d23e70c3ef7a4" ] || { echo "ABORT: V2_EngineV6 implementation codehash changed" >&2; exit 1; }
  local paused ver mcfee mcrate mc_count reward minstake
  paused=$(cast call "$ENGINE" "paused()(bool)" --rpc-url "$RPC" | awk '{print $1}')
  ver=$(cast call "$ENGINE" "version()(uint256)" --rpc-url "$RPC" | awk '{print $1}')
  mc_count=$(cast call "$MCR" "masterContesterCount()(uint256)" --rpc-url "$RPC" | awk '{print $1}')
  reward=$(cast call "$ENGINE" "getReward()(uint256)" --rpc-url "$RPC" | awk '{print $1}')
  minstake=$(cast call "$ENGINE" "getValidatorMinimum()(uint256)" --rpc-url "$RPC" | awk '{print $1}')
  echo "paused=$paused version=$ver masterContesterCount=$mc_count getReward=$reward validatorMinimum=$minstake"
  [ "$paused" = "false" ] || { echo "ABORT: engine paused" >&2; exit 1; }
  [ "$ver" = "6" ] || { echo "ABORT: engine version != 6" >&2; exit 1; }
  [ "$minstake" = "792936194346156930909" ] || echo "WARN: validator minimum moved (live=$minstake); re-derive economics before GO"
  # on-chain master contester list must be empty
  local mc_len
  mc_len=$(cast call "$MCR" "getMasterContesters()(address[])" --rpc-url "$RPC" | head -1)
  echo "mcr_getMasterContesters_head=$mc_len"
  echo "engine_aius_balance=$(cast call "$AIUS" "balanceOf(address)(uint256)" "$ENGINE" --rpc-url "$RPC" | awk '{print $1}')"
  echo "router_dust_aius=$(cast call "$AIUS" "balanceOf(address)(uint256)" 0xecAba4E6a4bC1E3DE3e996a8B2c89e8B0626C9a1 --rpc-url "$RPC" | awk '{print $1}')"
}

case "$MODE" in
  --dry-run)
    preflight
    echo "[dry-run] Solidity preflight simulation (no broadcast, no key needed)"
    forge script script/Preflight.s.sol:Preflight --rpc-url "$RPC" -vv
    echo "DRY-RUN COMPLETE. No transaction signed or broadcast."
    ;;
  --broadcast)
    echo "Use submit.sh --phase <deploy|stake|submit|solve|claim|withdraw-init|withdraw|sell> --broadcast" >&2
    exit 2
    ;;
  *)
    echo "usage: $0 --dry-run   (read-only preflight; export RPC_URL to override public fallback)" >&2
    exit 2
    ;;
esac
