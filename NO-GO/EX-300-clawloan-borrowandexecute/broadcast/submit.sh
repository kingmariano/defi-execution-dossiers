#!/usr/bin/env bash
# EX-300 guarded submission wrapper. At the 2026-12-30 pin all pools hold 0 USDC => ABORT.
# No Flashbots Protect on Base/Arbitrum/Optimism; Base/Arbitrum sequencers do not expose public mempool.
# Use own/trusted RPC; do not pre-publish signed tx on shared RPC.
set -euo pipefail
cd "$(dirname "$0")"
: "${PRIVATE_KEY:?set PRIVATE_KEY in env only (never commit)}"
[ "${CONFIRM_BROADCAST:-NO}" = "YES" ] || { echo "ABORT: set CONFIRM_BROADCAST=YES" >&2; exit 1; }
[ "${CONFIRM_TARGET_MAINNET:-NO}" = "YES" ] || { echo "ABORT: set CONFIRM_TARGET_MAINNET=YES" >&2; exit 1; }
CHAIN="${CHAIN:-base}"
case "$CHAIN" in
 base) RPC="${BASE_RPC_URL:-${RPC_URL:-}}"; POOL=0x3Dca46B18D3a49f36311fb7A9b444B6041241906; USDC=0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913; WANT=8453 ;;
 arb) RPC="${ARB_RPC_URL:-${RPC_URL:-}}"; POOL=0x8a184719997F77Ac315e08dCeDE74E3a9C19bd09; USDC=0xaf88d065e77c8cC2239327C5EDb3A432268e5831; WANT=42161 ;;
 op) RPC="${OP_RPC_URL:-${RPC_URL:-}}"; POOL=0x8a184719997F77Ac315e08dCeDE74E3a9C19bd09; USDC=0x0b2C639c533813f4Aa9D7837CAf62653d097Ff85; WANT=10 ;;
 *) echo "ABORT: CHAIN must be base|arb|op" >&2; exit 2 ;;
esac
[ -n "$RPC" ] || { echo "ABORT: set RPC env" >&2; exit 1; }
[ "$(cast chain-id --rpc-url "$RPC")" = "$WANT" ] || { echo "ABORT: wrong chain" >&2; exit 1; }
BAL=$(cast call "$USDC" "balanceOf(address)(uint256)" "$POOL" --rpc-url "$RPC" | awk '{print $1}')
python3 -c 'import sys; sys.exit(0 if int(sys.argv[1])>=5000002 else 1)' "$BAL" || { echo "ABORT: pool USDC balance $BAL < 5.000002 USDC; NO-GO at pin" >&2; exit 1; }
echo "Preflight OK: $CHAIN pool $POOL has $BAL USDC; broadcasting guarded script via trusted RPC"
read -r -p "Type BROADCAST to continue: " ok
[ "$ok" = "BROADCAST" ] || { echo aborted; exit 1; }
CHAIN="$CHAIN" FOUNDRY_OUT="${FOUNDRY_OUT:-/tmp/ex300_out}" FOUNDRY_CACHE_PATH="${FOUNDRY_CACHE_PATH:-/tmp/ex300_cache}" \
 FOUNDRY_BROADCAST="${FOUNDRY_BROADCAST:-/tmp/ex300_broadcast}" \
 forge script script/ClawloanDrain.s.sol:ClawloanDrainScript --rpc-url "$RPC" --broadcast --slow -vv
