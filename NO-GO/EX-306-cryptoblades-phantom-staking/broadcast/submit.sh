#!/usr/bin/env bash
# EX-306 Avalanche submission wrapper. NO-GO: only use for audit reproduction; never for profit.
# Avalanche C-Chain has no canonical Flashbots/MEV-Blocker private relay; submit via your own/trusted RPC.
set -euo pipefail
cd "$(dirname "$0")"

: "${RPC_URL:?set RPC_URL to an Avalanche C-Chain RPC in env}"
: "${PRIVATE_KEY:?set PRIVATE_KEY in env only (never commit)}"
[ "${CONFIRM_BROADCAST:-NO}" = "YES_I_UNDERSTAND_EX306_NO_GO" ] || { echo "ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX306_NO_GO" >&2; exit 1; }
CHAIN=$(cast chain-id --rpc-url "$RPC_URL")
[ "$CHAIN" = "43114" ] || { echo "ABORT: chain id $CHAIN != 43114" >&2; exit 1; }
STAKING=0xE8f14F0a5a5f059ae060664e0f165B7e5A52e4e5
SWM=0x7825D5dA2Ce0dcA8733e40685a01Bd2eD90FC800
[ "$(cast call "$STAKING" "paused()(bool)" --rpc-url "$RPC_URL" | awk '{print $1}')" = "false" ] || { echo "ABORT: staking paused" >&2; exit 1; }
[ "$(cast call "$STAKING" "failsafeModeActive()(bool)" --rpc-url "$RPC_URL" | awk '{print $1}')" = "false" ] || { echo "ABORT: failsafe active" >&2; exit 1; }
CODE=$(cast code "$STAKING" --rpc-url "$RPC_URL")
[ $(( (${#CODE}-2)/2 )) -eq 2141 ] || { echo "ABORT: staking proxy code size changed" >&2; exit 1; }
CODE=$(cast code "$SWM" --rpc-url "$RPC_URL")
[ $(( (${#CODE}-2)/2 )) -eq 2141 ] || { echo "ABORT: SWM proxy code size changed" >&2; exit 1; }
ACTION="${ACTION:-stake}"
echo "Preflight OK: Avalanche chain_id=43114, staking/SWM code OK. Submitting NO-GO reproduction ACTION=$ACTION via trusted RPC."
exec bash run.sh --broadcast
