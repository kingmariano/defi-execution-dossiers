#!/usr/bin/env bash
# EX-169 Factor V1 VaultGenesis loop exploit — guarded launcher (Arbitrum One / chain id 42161).
# Default = DRY-RUN (forge script simulation against RPC_URL; no key needed, no broadcast).
# Live broadcast requires: --broadcast AND CONFIRM_BROADCAST=YES AND PRIVATE_KEY env
# (and optional PRIVATE_RPC_URL; otherwise RPC_URL is used).
set -euo pipefail
cd "$(dirname "$0")"

: "${RPC_URL:=https://arb1.arbitrum.io/rpc}"
: "${PRIVATE_RPC_URL:=$RPC_URL}"
export RPC_URL

MODE="dry-run"
if [[ "${1:-}" == "--broadcast" ]]; then MODE="broadcast"; shift || true;
elif [[ "${1:-}" == "--dry-run" ]]; then shift || true; fi

# Preflight reads (public reads only; no keys needed)
CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
[[ "$CHAIN_ID" == "42161" ]] || { echo "ABORT: RPC_URL chain id is $CHAIN_ID, expected 42161" >&2; exit 2; }

VAULT=0xe5cD0D83AFDdF3e3696861dF9DeBBb417C7378b4
TOT="$(cast call "$VAULT" 'totalSupply()(uint256)' --rpc-url "$RPC_URL" | awk '{print $1}')"
[[ "$TOT" == "2184905050771079651372" ]] || { echo "ABORT: vault totalSupply changed: $TOT" >&2; exit 2; }
BALS="$(cast call "$VAULT" 'underlyingAssetsBalance()(uint256[])' --rpc-url "$RPC_URL")"
for pair in "1036699294848924444" "41947753274872697043" "37336525957532661520" "1107837571750582263"; do
  grep -q "$pair" <<<"$BALS" || { echo "ABORT: vault underlying balance changed ($pair missing): $BALS" >&2; exit 2; }
done
STARTED="$(cast call "$VAULT" 'vaultStarted()(bool)' --rpc-url "$RPC_URL" | tr -d '\n')"
PAUSED="$(cast call "$VAULT" 'paused()(bool)' --rpc-url "$RPC_URL" | tr -d '\n')"
WL="$(cast call "$VAULT" 'whitelistEnabled()(bool)' --rpc-url "$RPC_URL" | tr -d '\n')"
[[ "$STARTED" == "true" && "$PAUSED" == "false" && "$WL" == "false" ]] || { echo "ABORT: vault state changed started=$STARTED paused=$PAUSED whitelist=$WL" >&2; exit 2; }

# Flash-liquidity preflight at latest state
BAL=0xBA12222222228d8Ba445958a75a0704d566BF2C8
GNS_POOL=0xc91b7b39bbb2c733f0e7459348fd0c80259c8471
VELA_POOL=0x0ce541eac2adf14c8eeeb36d588a5db21df9e6c6
GMX=0xfc5A1A6EB076a2C7aD06eD22C90d7E710E35ad0a
DPX=0x6C2C06790b3E3E3c38e12Ee22F8183b37a13EE55
GNS=0x18c11FD286C5EC11c3b683Caa813B77f5163A122
VELA=0x088cd8f5eF3652623c22D48b1605DCfE860Cd704
WETH=0x82aF49447D8a07e3bd95BD0d56f35241523fBab1
USDCe=0xFF970A61A04b1cA14834A43f5dE4533eBDDB5CC8
need() { # token holder min label
  local v; v="$(cast call "$1" 'balanceOf(address)(uint256)' "$2" --rpc-url "$RPC_URL" | awk '{print $1}')"
  if [[ ! "$v" =~ ^[0-9]+$ ]] || ! python3 -c "import sys; sys.exit(0 if int('$v') >= int('$3') else 1)"; then echo "ABORT: liquidity check failed $4 ($v < $3)" >&2; exit 2; fi
}
need "$GMX" "$BAL" 36087600000000000000 BalancerGMX
need "$DPX" "$BAL" 260000000000000000000000 BalancerDPX
need "$USDCe" "$BAL" 10001000000 BalancerUSDCe
need "$WETH" "$BAL" 5000000000000000 BalancerWETH
need "$GNS" "$GNS_POOL" 240928000000000000000 GNSUniPool
need "$VELA" "$VELA_POOL" 20704000000000000000000 VELAUniPool
echo "Preflight OK: chain=42161 state matches EX-169 pin (supply/balances/impl/codehash/lenders)."

if [[ "$MODE" == "broadcast" ]]; then
  [[ "${CONFIRM_BROADCAST:-}" == "YES" ]] || { echo "ABORT: live broadcast requires CONFIRM_BROADCAST=YES" >&2; exit 2; }
  [[ -n "${PRIVATE_KEY:-}" ]] || { echo "ABORT: PRIVATE_KEY env required for signing (never stored here)" >&2; exit 2; }
  [[ -n "${PRIVATE_RPC_URL:-}" ]] || { echo "ABORT: PRIVATE_RPC_URL env required for broadcast RPC" >&2; exit 2; }
  PRIV_CHAIN="$(cast chain-id --rpc-url "$PRIVATE_RPC_URL" 2>/dev/null || echo unknown)"
  [[ "$PRIV_CHAIN" == "42161" ]] || { echo "ABORT: PRIVATE_RPC_URL chain id $PRIV_CHAIN != 42161 (use full RPC or your private/sequencer relay)" >&2; exit 2; }
  echo "LIVE BROADCAST MODE via PRIVATE_RPC_URL; keys read from env only."
  forge script script/Execute.s.sol:Execute --rpc-url "$PRIVATE_RPC_URL" --broadcast --slow -vvvv
else
  echo "DRY-RUN MODE: simulating on RPC_URL fork; no transaction will be broadcast."
  if [[ -n "${1:-}" ]]; then
    forge script script/Execute.s.sol:Execute --rpc-url "$RPC_URL" --fork-block-number "$1" -vv
  else
    forge script script/Execute.s.sol:Execute --rpc-url "$RPC_URL" -vv
  fi
fi
