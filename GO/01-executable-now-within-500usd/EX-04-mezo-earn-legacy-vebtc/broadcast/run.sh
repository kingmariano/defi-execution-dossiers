#!/usr/bin/env bash
# EX-04 Mezo Earn legacy veBTC drain — guarded wrapper.
# VERDICT: GO (executable_within_budget). Default is read-only preflight + fork tests.
# Never put keys or key-bearing RPC URLs in a file; export MEZO_RPC_URL and PRIVATE_KEY in env only.
set -euo pipefail
cd "$(dirname "$0")"

RPC="${MEZO_RPC_URL:-${RPC_URL:-}}"
if [ -z "$RPC" ]; then
  echo "ABORT: set MEZO_RPC_URL (or RPC_URL) to Mezo mainnet RPC; env only." >&2
  exit 1
fi

LEG=0x7D807e9CE1ef73048FEe9A4214e75e894ea25914
IMPL=0x3106675EDE4A64d70131247466FD8704A3d42123
IMPL_HASH=0xc9a6627aed090eca888d930de87817834bfe468129d98c4d9f8da6f199025e01
FWD=0xE6F919e62c370Ef04EDF4cA5E2a901Ea1aa87085
BTC=0x7b7C000000000000000000000000000000000000
CURRENT_VEBTC=0x3D4b1b884A7a1E59fE8589a3296EC8f8cBB6f279
BRIDGE_PRECOMPILE=0x7b7c000000000000000000000000000000000012
PIN_BLOCK="${PIN_BLOCK:-14056563}"
MODE="${1:---dry-run}"

preflight() {
  echo "== EX-04 Mezo legacy veBTC preflight (read-only) =="
  local chain head ts now age hash supply bal fwd curfwd minout cap
  chain=$(cast chain-id --rpc-url "$RPC")
  [ "$chain" = "31612" ] || { echo "ABORT: chain id $chain != 31612 (Mezo mainnet)" >&2; exit 1; }
  head=$(cast block-number --rpc-url "$RPC")
  ts=$(cast block "$head" --field timestamp --rpc-url "$RPC")
  now=$(date +%s)
  age=$((now - ts))
  echo "chain_id=31612 head_block=$head head_timestamp=$ts age_s=$age"
  if [ "$age" -gt 600 ]; then echo "ABORT: Mezo head stale (${age}s old)" >&2; exit 1; fi

  hash=$(cast keccak "$(cast code "$IMPL" --rpc-url "$RPC")")
  [ "$hash" = "$IMPL_HASH" ] || { echo "ABORT: legacy veBTC implementation codehash changed: $hash" >&2; exit 1; }
  echo "legacy_impl_codehash_ok=$IMPL_HASH (size=$(cast codesize "$IMPL" --rpc-url "$RPC"))"

  fwd=$(cast call "$LEG" "forwarder()(address)" --rpc-url "$RPC" | tr 'A-F' 'a-f')
  [ "$fwd" = "0xe6f919e62c370ef04edf4ca5e2a901ea1aa87085" ] || { echo "ABORT: legacy forwarder changed to $fwd" >&2; exit 1; }
  supply=$(cast call "$LEG" "supply()(uint256)" --rpc-url "$RPC" --json | jq -r '.[0]')
  bal=$(cast call "$BTC" "balanceOf(address)(uint256)" "$LEG" --rpc-url "$RPC" --json | jq -r '.[0]')
  echo "legacy_forwarder=$fwd legacy_supply=$supply legacy_btc_balance=$bal"
  [ "$supply" = "960000000000000" ] && [ "$bal" = "960000000000000" ] || { echo "ABORT: legacy supply/BTC balance changed (already drained or state moved)" >&2; exit 1; }

  curfwd=$(cast call "$CURRENT_VEBTC" "forwarder()(address)" --rpc-url "$RPC" | tr 'A-F' 'a-f')
  [ "$curfwd" = "0x0000000000000000000000000000000000000000" ] || { echo "ABORT: current veBTC forwarder no longer zero" >&2; exit 1; }
  echo "current_vebtc_forwarder=$curfwd (fixed)"

  for item in "4:0x23d8E5dF699CF9A6F88DAD42287163B74e72cdEb" "7:0xd16F12b1C5B1CFbc14893b620578196021E97e68" "14:0xE776A46359cB94a8C8e9f6b253292bA9fb1143a1"; do
    id="${item%%:*}"; victim="${item#*:}"
    owner=$(cast call "$LEG" "ownerOf(uint256)(address)" "$id" --rpc-url "$RPC" | tr 'A-F' 'a-f')
    [ "$owner" = "$(echo "$victim" | tr 'A-F' 'a-f')" ] || { echo "ABORT: NFT $id owner changed to $owner" >&2; exit 1; }
    locked=$(cast call "$LEG" "locked(uint256)(int128,uint256,bool)" "$id" --rpc-url "$RPC" | tr '\n' ' ')
    echo "legacy_nft_$id owner=$owner locked=$locked"
  done
  echo "bridge_min_out_btc_wei=$(cast call "$BRIDGE_PRECOMPILE" "getMinBridgeOutAmount(address)(uint256)" "$BTC" --rpc-url "$RPC" | awk '{print $1}')"
  cap=$(cast call "$BRIDGE_PRECOMPILE" "getOutflowCapacity(address)(uint256)" "$BTC" --rpc-url "$RPC" | head -1 | awk '{print $1}')
  echo "bridge_outflow_capacity_btc_wei=$cap"
  [ "$cap" -ge 960000000000000 ] || { echo "ABORT: bridge outflow capacity < drain amount" >&2; exit 1; }
}

case "$MODE" in
  --dry-run)
    preflight
    if [ -z "${PRIVATE_KEY:-}" ]; then
      PRIVATE_KEY=$(cast wallet new --json | jq -r '.data[0].private_key')
      export PRIVATE_KEY
      trap 'unset PRIVATE_KEY' EXIT
      echo "Using an ephemeral in-memory test signer for local dry-run (never printed/written)."
    fi
    echo "[dry-run] Fork verification at pinned Mezo block $PIN_BLOCK"
    FOUNDRY_OUT="${FOUNDRY_OUT:-/tmp/ex04_mezo_out}" \
    FOUNDRY_CACHE_PATH="${FOUNDRY_CACHE_PATH:-/tmp/ex04_mezo_cache}" \
      forge test --fork-url "$RPC" --fork-block-number "$PIN_BLOCK" --match-path test/MezoLegacyFork.t.sol -vv
    echo "[dry-run] Script build/simulation (--skip-simulation; local BTC precompile stub)"
    mkdir -p /tmp/ex04_mezo_broadcast
    FOUNDRY_OUT="${FOUNDRY_OUT:-/tmp/ex04_mezo_out}" \
    FOUNDRY_CACHE_PATH="${FOUNDRY_CACHE_PATH:-/tmp/ex04_mezo_cache}" \
    FOUNDRY_BROADCAST=/tmp/ex04_mezo_broadcast \
      forge script script/MezoLegacyDrain.s.sol:MezoLegacyDrain \
      --rpc-url "$RPC" --fork-block-number "$PIN_BLOCK" --skip-simulation -vv
    echo "DRY-RUN COMPLETE. Expected total drain 960000000000000 wei (0.00096 BTC)."
    ;;
  --broadcast)
    : "${PRIVATE_KEY:?set PRIVATE_KEY in env only (never commit)}"
    [ "${CONFIRM_BROADCAST:-NO}" = "YES" ] || { echo "ABORT: set CONFIRM_BROADCAST=YES" >&2; exit 1; }
    [ "${CONFIRM_MEZO_MAINNET:-NO}" = "YES" ] || { echo "ABORT: set CONFIRM_MEZO_MAINNET=YES" >&2; exit 1; }
    preflight
    echo "[LIVE] broadcasting atomic MezoLegacyAtomicDrain (constructor drains NFTs 4/7/14 to sender)"
    read -r -p "Type BROADCAST to continue: " ok
    [ "$ok" = "BROADCAST" ] || { echo "aborted"; exit 1; }
    GAS_LIMIT="${GAS_LIMIT:-6000000}"
    FOUNDRY_OUT="${FOUNDRY_OUT:-/tmp/ex04_mezo_out}" \
    FOUNDRY_CACHE_PATH="${FOUNDRY_CACHE_PATH:-/tmp/ex04_mezo_cache}" \
    FOUNDRY_BROADCAST=/tmp/ex04_mezo_broadcast \
      forge script script/MezoLegacyDrain.s.sol:MezoLegacyDrain \
      --rpc-url "$RPC" --broadcast --skip-simulation --gas-limit "$GAS_LIMIT" -vvv
    ;;
  *)
    echo "usage: $0 [--dry-run|--broadcast]  (export MEZO_RPC_URL; for broadcast PRIVATE_KEY, CONFIRM_BROADCAST=YES, CONFIRM_MEZO_MAINNET=YES)" >&2
    exit 2
    ;;
esac
