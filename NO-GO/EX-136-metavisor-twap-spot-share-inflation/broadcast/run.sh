#!/usr/bin/env bash
# Guarded runner for EX-136 (Metavisor TWAP/spot share inflation, Polygon).
# Default mode = local dry-run/simulation only. NO-GO package (expected net ~$0.65).
set -euo pipefail
cd "$(dirname "$0")"

: "${RPC_URL:?set RPC_URL to Polygon RPC (env only; use a private/protected endpoint for broadcast)}"
: "${PRIVATE_KEY:?set PRIVATE_KEY in env (never passed on the command line)}"

CHAIN_ID=$(cast chain-id --rpc-url "$RPC_URL")
if [ "$CHAIN_ID" != "137" ]; then echo "ABORT: chain id $CHAIN_ID != 137 (Polygon)"; exit 2; fi

VAULT=0x0c01151D4c9A35bd1A0B6De554fB6d04dc5984db
POOL=0xA374094527e1673A86dE625aa59517c5dE346d32
IMPL=0x9617Ec98f57586b44a7EF0c6ac25C61988597C18
HELPER=0x498f869cdfa59076c11fed54212bcd30ababe6d2
BAL=0xBA12222222228d8Ba445958a75a0704d566BF2C8
WPOL=0x0d500B1d8E8eF31E21C99d1Db9A6444d3ADf1270
USDC=0x2791Bca1f2de4661ED88A30C99A7a9449Aa84174
REG=0x25f47fEF4D6471a8b9Cb93197E1bdAa4a256EE23

codehash() { cast code "$1" --rpc-url "$RPC_URL" | xargs cast keccak; }
[ "$(codehash "$IMPL")" = "0x8d0387b1068e435408c8131ef1420cf4a3464d26aa4efca4354ce6a5b0e9faae" ] || { echo "ABORT: vault implementation codehash mismatch"; exit 3; }
[ "$(codehash "$HELPER")" = "0xd6c31af944ac65b8da64e177145e4b29067afbb6ece9e292b8ec7827e26be6f9" ] || { echo "ABORT: helper codehash mismatch"; exit 4; }
[ "$(codehash "$POOL")" = "0x230caddacc60e8bb7a5efebd2d7589022adfecd4b86140fae1835eb7ba8cedca" ] || { echo "ABORT: pool bytecode changed"; exit 5; }

# Balancer flash liquidity must cover 805,000 WPOL + 400 USDC.
BAL_WPOL=$(cast call "$WPOL" "balanceOf(address)(uint256)" "$BAL" --rpc-url "$RPC_URL" | awk '{print $1}')
BAL_USDC=$(cast call "$USDC" "balanceOf(address)(uint256)" "$BAL" --rpc-url "$RPC_URL" | awk '{print $1}')
[ "${BAL_WPOL:-0}" -ge 805000000000000000000000 ] || { echo "ABORT: Balancer WPOL liquidity < 805,000 WPOL (got $BAL_WPOL)"; exit 6; }
[ "${BAL_USDC:-0}" -ge 400000000 ] || { echo "ABORT: Balancer USDC liquidity < 400 USDC (got $BAL_USDC)"; exit 7; }

# Vault must remain live with the expected spec and USDC idle reserve.
SPEC=$(cast call "$REG" "vaultSpec(address)((int24,int24,uint32,uint256))" "$VAULT" --rpc-url "$RPC_URL")
echo "vaultSpec=$SPEC"
case "$SPEC" in *"10250"* ) ;; *) echo "ABORT: priceThreshold changed from 10250 ($SPEC)"; exit 8 ;; esac
VAULT_USDC=$(cast call "$USDC" "balanceOf(address)(uint256)" "$VAULT" --rpc-url "$RPC_URL" | awk '{print $1}')
[ "${VAULT_USDC:-0}" -ge 50000000 ] || { echo "ABORT: vault idle USDC below 50 USDC baseline (got $VAULT_USDC)"; exit 9; }
POOL_TICK=$(cast call "$POOL" "slot0()(uint160,int24,uint16,uint16,uint16,uint8,bool)" --rpc-url "$RPC_URL" | sed -n '2p' | awk '{print $1}')
echo "PRECHECK OK chain=137 vault=$VAULT tick=$POOL_TICK vaultUSDC=$VAULT_USDC balancerWPOL=$BAL_WPOL balancerUSDC=$BAL_USDC"
echo "NOTE: NO-GO economics (~0.77 USDC gross / ~0.65 USD all-in net). This package is for audit/reproduction only."
echo "Simulation runs against the state visible at RPC_URL; for exact reproduction use an archive RPC and fork block 99628950."

if [ "${1:-}" = "--broadcast" ]; then
  if [ "${CONFIRM_BROADCAST:-}" != "YES_I_UNDERSTAND_BROADCAST" ]; then
    echo "ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND_BROADCAST to broadcast"; exit 10
  fi
  forge script script/Exploit.s.sol:MetavisorScript --rpc-url "$RPC_URL" --broadcast -vvv
else
  forge script script/Exploit.s.sol:MetavisorScript --rpc-url "$RPC_URL" -vvvv
  echo "Dry-run complete (no broadcast). Broadcast is refused unless CONFIRM_BROADCAST=YES_I_UNDERSTAND_BROADCAST ./run.sh --broadcast"
fi
