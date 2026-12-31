#!/usr/bin/env bash
# EX-270 — Nordstern RevenueCollector incoming-token sweep (Ethereum mainnet, chain id 1).
# VERDICT: NO-GO (live liquid unaccounted ~$0.106 marks; STRCx exit $0.057; gas ~$0.019;
# max net ~$0.038; one-off historic exploit was $2.30 at block 26659371, not a recurring stream).
# Default: DRY-RUN (preflight + fork test at pin 26740262; no signing, no broadcast).
# Broadcast requires --broadcast + CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX270 + PRIVATE_KEY +
# PRIVATE_RPC_URL (Flashbots Protect / MEV Blocker) and TOKEN. Never prints keys.
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"
if [ "${1:-}" = "--broadcast" ]; then MODE="broadcast"; elif [ -n "${1:-}" ]; then
  echo "usage: $0 [--broadcast]" >&2; exit 2
fi
RPC_URL="${RPC_URL:-https://ethereum-rpc.publicnode.com}"
COLLECTOR=0x28BF6006d87De7F44445905Aa4f5CB8C0D8cbA02
TOKEN="${TOKEN:-0x1aad217b8f78dba5e6693460e8470f8b1a3977f3}"

CHAIN_ID=$(cast chain-id --rpc-url "$RPC_URL")
[ "$CHAIN_ID" = "1" ] || { echo "ABORT: chain id $CHAIN_ID != 1"; exit 1; }
BLOCK=$(cast block-number --rpc-url "$RPC_URL")
CODE=$(cast code "$COLLECTOR" --rpc-url "$RPC_URL")
CODELEN=$(( (${#CODE} - 2) / 2 ))
OWNER=$(cast call "$COLLECTOR" "owner()(address)" --rpc-url "$RPC_URL")
ACTUAL=$(cast call "$TOKEN" "balanceOf(address)(uint256)" "$COLLECTOR" --rpc-url "$RPC_URL" | awk '{print $1}')
TRACKED=$(cast call "$COLLECTOR" "balances(address)(uint256)" "$TOKEN" --rpc-url "$RPC_URL" | awk '{print $1}')
INCOMING=$(( ACTUAL > TRACKED ? ACTUAL - TRACKED : 0 ))

echo "PREFLIGHT chain=$CHAIN_ID block=$BLOCK collector=$COLLECTOR code_bytes=$CODELEN owner=$OWNER"
echo "PREFLIGHT token=$TOKEN actual=$ACTUAL tracked=$TRACKED incoming=$INCOMING"

[ "$CODELEN" = "2650" ] || { echo "ABORT: collector code size $CODELEN != 2650"; exit 1; }
[ "$OWNER" = "0x2Bfd1fc5e25a8F55C2E849492ad7966EA8A0dd9E" ] || { echo "ABORT: owner changed ($OWNER)"; exit 1; }
[ "$INCOMING" -gt 0 ] || { echo "ABORT: no unaccounted incoming for $TOKEN (incoming=0)"; exit 1; }

cat <<'WARN'
WARNING (NO-GO): Current liquid unaccounted marks are ERC20-priced $0.182 (STRCx $0.128 mark;
exit quote only $0.057133 USDC, A7A5 $0.0116, QNT $0.0093, aEthWETH $0.0129, aEthUSDC $0.0098,
KISHU $0.0025, eETH $0.0029); iDoge 92,095.9 has no Uniswap V2/V3 pair and no observable liquid exit
(realizable $0). At sampled 0.0403 gwei / ETH $1,539, 381,944 gas costs ~$0.0237, so only STRCx
sweep+approve+swap nets ~$0.0334 USDC (at 0.064 gwei ~$0.019). The historic one-off exploit at block
26659371 ($2.30) is not a repeatable stream (no non-spam incoming fees since Dec 16). Do NOT broadcast.
WARN

if [ "$MODE" = "broadcast" ]; then
  [ "${CONFIRM_BROADCAST:-NO}" = "YES_I_UNDERSTAND_EX270" ] || { echo "ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX270"; exit 1; }
  : "${PRIVATE_KEY:?set PRIVATE_KEY in env}"
  : "${PRIVATE_RPC_URL:?set PRIVATE_RPC_URL to Flashbots Protect REDACTED or MEV Blocker https://rpc.mevblocker.io}"
  [ "$(cast chain-id --rpc-url "$PRIVATE_RPC_URL")" = "1" ] || { echo "ABORT: PRIVATE_RPC_URL wrong chain"; exit 1; }
  SENDER=$(cast wallet address --private-key "$PRIVATE_KEY")
  SBAL=$(cast balance "$SENDER" --rpc-url "$RPC_URL")
  echo "BROADCAST sender=$SENDER balance_wei=$SBAL token=$TOKEN via PRIVATE_RPC_URL"
  CONFIRM_BROADCAST="$CONFIRM_BROADCAST" TOKEN="$TOKEN" forge script script/Ex270Sweep.s.sol:Ex270Sweep --rpc-url "$PRIVATE_RPC_URL" --broadcast -vvvv
else
  FORK_RPC_URL="${FORK_RPC_URL:-$RPC_URL}"
  [ -n "$FORK_RPC_URL" ] || { echo "ABORT: set FORK_RPC_URL to an archive-capable Ethereum RPC for pinned fork"; exit 1; }
  export FORK_RPC_URL
  echo "DRY-RUN (no signing, no broadcast): state pin 26740262; fork test at pin 26740453."
  forge test --match-path test/Ex270Fork.t.sol -vv
  echo "DRY-RUN complete: no transaction signed or broadcast."
fi
