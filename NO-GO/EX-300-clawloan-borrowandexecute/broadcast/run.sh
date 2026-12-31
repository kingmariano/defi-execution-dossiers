#!/usr/bin/env bash
# EX-300 Clawloan borrowAndExecute drain — guarded wrapper (Base/Arbitrum/Optimism).
# VERDICT: NO-GO at pin (all pools hold 0 USDC). Default --dry-run is read-only.
# Never put keys or key-bearing RPC URLs in any file; export env only.
set -euo pipefail
cd "$(dirname "$0")"
MODE="${1:---dry-run}"
CHAIN="${CHAIN:-base}"
PIN_BLOCK="${PIN_BLOCK:-0}"
case "$CHAIN" in
  base) RPC="${BASE_RPC_URL:-${RPC_URL:-}}"; POOL_V2=0x3Dca46B18D3a49f36311fb7A9b444B6041241906; POOL_V1=0x8a184719997F77Ac315e08dCeDE74E3a9C19bd09; USDC=0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913; WANT_CHAIN=8453; HASH=0xd6a7426aa9ca3c32449210bdc9993c5d24f76a0b42b1a03deb3bbac4d427c7d2; WANT_RPC=77023903 ;;
  arb) RPC="${ARB_RPC_URL:-${RPC_URL:-}}"; POOL_V2=0x8a184719997F77Ac315e08dCeDE74E3a9C19bd09; POOL_V1=; USDC=0xaf88d065e77c8cC2239327C5EDb3A432268e5831; WANT_CHAIN=42161; HASH=0x2251049910426c56a9a24571d6e078c61bf789d164bea976608134ea8c2cd547; WANT_RPC=537911745 ;;
  op) RPC="${OP_RPC_URL:-${RPC_URL:-}}"; POOL_V2=0x8a184719997F77Ac315e08dCeDE74E3a9C19bd09; POOL_V1=; USDC=0x0b2C639c533813f4Aa9D7837CAf62653d097Ff85; WANT_CHAIN=10; HASH=0x062deb25f994d10003254ea6040ff83b6082397864f405c0e563ce6d9ac520d9; WANT_RPC=161498192 ;;
  *) echo "ABORT: CHAIN must be base|arb|op" >&2; exit 2 ;;
esac
[ -n "$RPC" ] || { echo "ABORT: set ${CHAIN^^}_RPC_URL (or RPC_URL); env only" >&2; exit 1; }
preflight() {
  local cid head hash bal paused
  cid=$(cast chain-id --rpc-url "$RPC"); [ "$cid" = "$WANT_CHAIN" ] || { echo "ABORT: chain $cid != $WANT_CHAIN" >&2; exit 1; }
  head=$(cast block-number --rpc-url "$RPC")
  hash=$(cast keccak "$(cast code "$POOL_V2" --rpc-url "$RPC")")
  [ "$hash" = "$HASH" ] || { echo "ABORT: V2 codehash changed $hash" >&2; exit 1; }
  paused=$(cast call "$POOL_V2" "paused()(bool)" --rpc-url "$RPC")
  bal=$(cast call "$USDC" "balanceOf(address)(uint256)" "$POOL_V2" --rpc-url "$RPC" | awk '{print $1}')
  echo "chain=$CHAIN id=$cid head=$head v2_codehash=$hash paused=$paused v2_usdc_balance=$bal"
  if [ -n "$POOL_V1" ]; then
    local h1 b1 p1
    h1=$(cast keccak "$(cast code "$POOL_V1" --rpc-url "$RPC")")
    [ "$h1" = "0xf23a211ed58b2cd60cc98aff7a284960432396af74a752eee7edb095a312a0c2" ] || { echo "ABORT: V1 codehash changed $h1" >&2; exit 1; }
    b1=$(cast call "$USDC" "balanceOf(address)(uint256)" "$POOL_V1" --rpc-url "$RPC" | awk '{print $1}')
    echo "v1_codehash=$h1 v1_usdc_balance=$b1"
  fi
}
case "$MODE" in
  --dry-run)
    preflight
    FOUNDRY_OUT="${FOUNDRY_OUT:-/tmp/ex300_out}" FOUNDRY_CACHE_PATH="${FOUNDRY_CACHE_PATH:-/tmp/ex300_cache}" PIN_BLOCK="$PIN_BLOCK" \
      forge test --match-path test/ClawloanState.t.sol -vv --fork-retries 3 --fork-retry-backoff 1 -j 1
    echo "NO-GO at pin: all live pools hold 0 USDC; package intentionally refuses broadcast. Fork tests prove live bytecode path."
    ;;
  --broadcast)
    : "${PRIVATE_KEY:?set PRIVATE_KEY in env only (never commit)}"
    [ "${CONFIRM_BROADCAST:-NO}" = "YES" ] || { echo "ABORT: set CONFIRM_BROADCAST=YES" >&2; exit 1; }
    [ "${CONFIRM_TARGET_MAINNET:-NO}" = "YES" ] || { echo "ABORT: set CONFIRM_TARGET_MAINNET=YES" >&2; exit 1; }
    preflight
    OWNER=$(cast wallet address --private-key "$PRIVATE_KEY")
    echo "[LIVE] ClawloanDrain (only proceeds if pool balance >= 5 USDC + 2 units)"
    read -r -p "Type BROADCAST to continue on $CHAIN mainnet: " ok
    [ "$ok" = "BROADCAST" ] || { echo aborted; exit 1; }
    FOUNDRY_OUT="${FOUNDRY_OUT:-/tmp/ex300_out}" FOUNDRY_CACHE_PATH="${FOUNDRY_CACHE_PATH:-/tmp/ex300_cache}" \
      FOUNDRY_BROADCAST="${FOUNDRY_BROADCAST:-/tmp/ex300_broadcast}" \
      forge script script/ClawloanDrain.s.sol:ClawloanDrainScript --rpc-url "$RPC" --broadcast --slow -vv
    ;;
  *) echo "usage: $0 [--dry-run|--broadcast] (CHAIN=base|arb|op; export <CHAIN>_RPC_URL; broadcast needs PRIVATE_KEY+CONFIRM_BROADCAST=YES+CONFIRM_TARGET_MAINNET=YES)" >&2; exit 2 ;;
esac
