#!/usr/bin/env bash
# EX-180 EL-Casino Rooms V6 HiLo two-step exit (Robinhood Chain, chainId 4663)
# VERDICT: NO-GO. Bug is live, but WTF/WETH 1% pool 0x8c0C... holds only 0.0001804 WETH (~$0.28);
# acquisition+exit round trip + gas leaves no positive net and profit is below Across minDeposit.
# Default: preflight + fork-proof dry-run (no broadcast, no key needed).
# Broadcast requires BOTH --broadcast AND CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX180 and ACTION=open|reveal|request|claim|settle.
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"
if [ "${1:-}" = "--broadcast" ]; then MODE="broadcast"; fi
if [ "${1:-}" != "" ] && [ "${1:-}" != "--broadcast" ]; then echo "usage: $0 [--broadcast]"; exit 2; fi

: "${RPC_URL:?set RPC_URL (Robinhood Chain chain id 4663 RPC; archive state for fork proof)}"
GAME=0x7Fa82e87c6b72c323aA60E215376450A30536d61
WTF=0x334eCF7C48AF13c035d17856f980699Aa76f47fd
POOL=0x8c0C346DB1fC61C710e45fe50A767a50febee776
WETH=0x0Bd7D308f8E1639FAb988df18A8011f41EAcAD73

CHAIN_ID=$(cast chain-id --rpc-url "$RPC_URL")
[ "$CHAIN_ID" = "4663" ] || { echo "ABORT: chain id $CHAIN_ID != 4663"; exit 1; }
LATEST=$(cast block-number --rpc-url "$RPC_URL")
VERSION=$(cast call "$GAME" 'version()(uint256)' --rpc-url "$RPC_URL" | awk '{print $1}')
PAUSED=$(cast call "$GAME" 'paused()(bool)' --rpc-url "$RPC_URL" | awk '{print $1}')
TOKEN=$(cast call "$GAME" 'token()(address)' --rpc-url "$RPC_URL" | awk '{print $1}')
POOL_BAL=$(cast call "$GAME" 'poolBalance()(uint128)' --rpc-url "$RPC_URL" | awk '{print $1}')
LOCKED=$(cast call "$GAME" 'lockedLiability()(uint128)' --rpc-url "$RPC_URL" | awk '{print $1}')
SHARES=$(cast call "$GAME" 'totalShares()(uint256)' --rpc-url "$RPC_URL" | awk '{print $1}')
STREAKS=$(cast call "$GAME" 'totalStreaks()(uint256)' --rpc-url "$RPC_URL" | awk '{print $1}')
POOL_WETH=$(cast call "$WETH" 'balanceOf(address)(uint256)' "$POOL" --rpc-url "$RPC_URL" | awk '{print $1}')
GAS_PRICE=$(cast gas-price --rpc-url "$RPC_URL")

echo "PREFLIGHT chain=$CHAIN_ID latest_block=$LATEST game=$GAME version=$VERSION paused=$PAUSED token=$TOKEN"
echo "PREFLIGHT poolBalance=$POOL_BAL lockedLiability=$LOCKED totalShares=$SHARES totalStreaks=$STREAKS"
echo "PREFLIGHT pool_WETH_liquidity_wei=$POOL_WETH gasPrice=$GAS_PRICE"

[ "$VERSION" = "6" ] || { echo "ABORT: version != 6"; exit 1; }
[ "$PAUSED" = "false" ] || { echo "ABORT: game paused"; exit 1; }
[ "$TOKEN" = "$WTF" ] || { echo "ABORT: token != WTF (0x334e...)"; exit 1; }
[ "$POOL_WETH" -gt 0 ] || { echo "ABORT: pool has no WETH exit liquidity"; exit 1; }

cat <<'WARN'
WARNING (NO-GO): The V6 HiLo exit bug is real and fork-proven, but the official WTF/WETH 1% pool
0x8c0C346DB1fC61C710e45fe50A767a50febee776 holds only 0.0001804 WETH (~$0.28). Selling 689,783 WTF
proceeds extracts at most that WETH (fork-measured net +0.0001434 WETH / $0.219 before gas, -$0.026 all-in
after gas and Across round-trip fees); profit asset is unsupported by Across and below its minDeposit.
Do not broadcast for profit. This package is for auditability/reproducibility only.
WARN

if [ "$MODE" = "broadcast" ]; then
  [ "${CONFIRM_BROADCAST:-NO}" = "YES_I_UNDERSTAND_EX180" ] || { echo "ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX180"; exit 1; }
  : "${PRIVATE_KEY:?set PRIVATE_KEY in env (never echo or store)}"
  : "${ACTION:?set ACTION=open|reveal|request|claim|settle}"
  case "$ACTION" in open|reveal|request|claim|settle) ;; *) echo "ABORT: bad ACTION=$ACTION"; exit 1;; esac
  PRIVATE_RPC_URL="${PRIVATE_RPC_URL:-$RPC_URL}"
  echo "BROADCASTING staged ACTION=$ACTION via $PRIVATE_RPC_URL (Robinhood has no public pending-tx mempool; sequencer FIFO). Expected net is negative."
  forge script script/StagedAttack.s.sol:StagedAttack --rpc-url "$PRIVATE_RPC_URL" --broadcast -vvvv
else
  echo "DRY-RUN (no broadcast, no key): fork proof tests at pinned block 145888100"
  forge test -vv
fi
