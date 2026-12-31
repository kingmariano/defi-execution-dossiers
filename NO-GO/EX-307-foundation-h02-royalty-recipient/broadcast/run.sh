#!/usr/bin/env bash
# EX-307 Foundation H-02 royalty recipient — guarded wrapper (NO-GO; victim-gated).
# Default is read-only preflight + fresh-pin fork tests + script dry-run. Broadcast requires explicit env confirmation.
# Never put keys or key-bearing RPC URLs in files; export RPC_URL and PRIVATE_KEY from env only.
set -euo pipefail
cd "$(dirname "$0")"

RPC="${RPC_URL:-https://ethereum-rpc.publicnode.com}"
MODE="${1:---dry-run}"

MARKET=0xcDA72070E455bb31C7690a170224Ce43623d0B6f
MARKET_IMPL=0x60D0A9f06B4cd5ac1CC3824F7Dad156693dBD328
MARKET_UTILS=0xB6D575c22872621F8C99ad5384E818Be22454af3
FETH=0x49128CF8ABe9071ee24540a296b5DED3F9D50443
REGISTRY=0xaD2184FB5DBcfC05d8f056542fB25b04fa32A95D
FND_NFT721=0x3B3ee1931Dc30C1957379FAc9aba94D1C48a5405
IMPL_SLOT=0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc

preflight() {
  echo "== EX-307 Foundation H-02 preflight (NO-GO; read-only) =="
  local chain
  chain=$(cast chain-id --rpc-url "$RPC")
  [ "$chain" = "1" ] || { echo "ABORT: chain id $chain != 1 (Ethereum mainnet)" >&2; exit 1; }
  local c
  c=$(cast code "$MARKET" --rpc-url "$RPC"); [ $(( (${#c}-2)/2 )) -eq 2261 ] || { echo "ABORT: Market proxy code size changed" >&2; exit 1; }
  c=$(cast code "$MARKET_IMPL" --rpc-url "$RPC"); [ $(( (${#c}-2)/2 )) -eq 20565 ] || { echo "ABORT: Market impl code size changed" >&2; exit 1; }
  c=$(cast code "$MARKET_UTILS" --rpc-url "$RPC"); [ $(( (${#c}-2)/2 )) -eq 6561 ] || { echo "ABORT: MarketUtils code size changed" >&2; exit 1; }
  c=$(cast code "$FETH" --rpc-url "$RPC"); [ $(( (${#c}-2)/2 )) -eq 2141 ] || { echo "ABORT: FETH proxy code size changed" >&2; exit 1; }
  local slot
  slot=$(cast storage "$MARKET" "$IMPL_SLOT" --rpc-url "$RPC" | tr -d '\n')
  [ "${slot,,}" = "0x00000000000000000000000060d0a9f06b4cd5ac1cc3824f7dad156693dbd328" ] || { echo "ABORT: Market impl slot changed: $slot" >&2; exit 1; }
  local mu feth
  mu=$(cast call "$MARKET" "getMarketUtilsAddress()(address)" --rpc-url "$RPC" | awk '{print $1}')
  feth=$(cast call "$MARKET" "getFethAddress()(address)" --rpc-url "$RPC" | awk '{print $1}')
  [ "${mu,,}" = "${MARKET_UTILS,,}" ] || { echo "ABORT: MarketUtils getter changed: $mu" >&2; exit 1; }
  [ "${feth,,}" = "${FETH,,}" ] || { echo "ABORT: FETH getter changed: $feth" >&2; exit 1; }
  local override_allowed
  override_allowed=$(cast call "$REGISTRY" "overrideAllowed(address)(bool)" "$FND_NFT721" --rpc-url "$RPC" | awk '{print $1}')
  echo "Preflight OK: chain=1 Market/Utils/FETH code+impl OK; RoyaltyRegistry.overrideAllowed(existing)=$override_allowed"
  echo "WARNING: VERDICT NO-GO — exploit requires victim to approve+list NFT from attacker-controlled collection; cannot be forced."
}

case "$MODE" in
  --dry-run)
    preflight
    if [ -n "${ETH_FORK_RPC:-}" ]; then
      echo "[dry-run] Running fresh-pin fork tests at Ethereum block 26739869"
      FOUNDRY_OUT="${FOUNDRY_OUT:-/tmp/ex307_out}" FOUNDRY_CACHE_PATH="${FOUNDRY_CACHE_PATH:-/tmp/ex307_cache}" \
        forge test --match-path test/FoundationFresh.t.sol -vv
    else
      echo "[dry-run] ETH_FORK_RPC not set; skipping archive fork test (pass ETH_FORK_RPC for fresh-pin fork)."
    fi
    echo "[dry-run] Script preflight simulation (no broadcast, no key needed)"
    FOUNDRY_OUT="${FOUNDRY_OUT:-/tmp/ex307_out}" FOUNDRY_CACHE_PATH="${FOUNDRY_CACHE_PATH:-/tmp/ex307_cache}" \
      forge script script/FoundationH02Demo.s.sol:FoundationH02Demo --rpc-url "$RPC" -vv
    echo "DRY-RUN COMPLETE. No transaction signed/broadcast."
    ;;
  --broadcast)
    [ "${CONFIRM_BROADCAST:-NO}" = "YES_I_UNDERSTAND_EX307_NO_GO" ] || { echo "ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX307_NO_GO explicitly" >&2; exit 1; }
    [ -n "${PRIVATE_KEY:-}" ] || { echo "ABORT: set PRIVATE_KEY in env only (never commit)" >&2; exit 1; }
    preflight
    ACTION="${ACTION:-deploy}"
    echo "[LIVE] Broadcasting EX-307 NO-GO reproduction ACTION=$ACTION via $RPC (key from env, never printed)"
    FOUNDRY_OUT="${FOUNDRY_OUT:-/tmp/ex307_out}" FOUNDRY_CACHE_PATH="${FOUNDRY_CACHE_PATH:-/tmp/ex307_cache}" \
      forge script script/FoundationH02Demo.s.sol:FoundationH02Demo --rpc-url "$RPC" --broadcast --gas-limit "${GAS_LIMIT:-2000000}" -vvv
    ;;
  *)
    echo "usage: $0 [--dry-run|--broadcast] (export RPC_URL; broadcast also PRIVATE_KEY, CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX307_NO_GO, ACTION=deploy|buy)" >&2
    exit 2
    ;;
esac
