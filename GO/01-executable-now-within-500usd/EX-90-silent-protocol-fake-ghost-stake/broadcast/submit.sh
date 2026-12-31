#!/usr/bin/env bash
# EX-90 Ethereum mainnet submission wrapper. Use a private mempool endpoint to avoid public copycats.
# Flashbots Protect: REDACTED ; MEV Blocker: https://rpc.mevblocker.io
set -euo pipefail
cd "$(dirname "$0")"

: "${PRIVATE_KEY:?set PRIVATE_KEY in env only (never commit)}"
[ "${CONFIRM_BROADCAST:-NO}" = "YES" ] || { echo "ABORT: set CONFIRM_BROADCAST=YES" >&2; exit 1; }
[ "${CONFIRM_MAINNET:-NO}" = "YES" ] || { echo "ABORT: set CONFIRM_MAINNET=YES" >&2; exit 1; }
RPC="${PRIVATE_RPC_URL:-REDACTED}"
CHAIN=$(cast chain-id --rpc-url "$RPC")
[ "$CHAIN" = "1" ] || { echo "ABORT: chain id $CHAIN != 1" >&2; exit 1; }
RD=0xEc9d072e09641FB70Ac8B7B5Cda6217D0c517398
[ "$(cast keccak "$(cast code "$RD" --rpc-url "$RPC")")" = "0x514d272e7f7547e049274b9f55c98959f264cb0dc5e03af55f0320aa166106c4" ] || { echo "ABORT: RewardDistributor codehash changed" >&2; exit 1; }
[ "$(cast call "$RD" "paused()(bool)" --rpc-url "$RPC" | awk '{print $1}')" = "false" ] || { echo "ABORT: paused" >&2; exit 1; }
[ "$(cast call "$RD" "isInitialized()(bool)" --rpc-url "$RPC" | awk '{print $1}')" = "true" ] || { echo "ABORT: not initialized" >&2; exit 1; }
ACTION="${ACTION:-stake}"
echo "Preflight OK: Ethereum chain_id=1, RewardDistributor codehash/state OK. Submitting via private RPC $RPC"
echo "ACTION=$ACTION STAKE_COUNT=${STAKE_COUNT:-20}"
read -r -p "Type BROADCAST to continue on Ethereum mainnet: " ok
[ "$ok" = "BROADCAST" ] || { echo "aborted"; exit 1; }
ACTION="$ACTION" STAKE_COUNT="${STAKE_COUNT:-20}" \
FOUNDRY_OUT="${FOUNDRY_OUT:-/tmp/ex90_out}" \
    FOUNDRY_BROADCAST="${FOUNDRY_BROADCAST:-/tmp/ex90_broadcast}" \
FOUNDRY_CACHE_PATH="${FOUNDRY_CACHE_PATH:-/tmp/ex90_cache}" \
  forge script script/SilentExploit.s.sol:SilentExploit --rpc-url "$RPC" --broadcast --gas-limit "${GAS_LIMIT:-8000000}" -vvv
