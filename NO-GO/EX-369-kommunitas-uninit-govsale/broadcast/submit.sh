#!/usr/bin/env bash
# EX-369 Kommunitas uninitialized implementation drain - guarded launcher.
# Default = DRY-RUN simulation. Live broadcast requires --broadcast,
# CONFIRM_BROADCAST=YES, ACKNOWLEDGE_NO_GO=YES_ILLIQUID_EXIT (the drained
# Polygon KOM has only ~$0.38 permissionless DEX exit liquidity), and
# PRIVATE_RPC_URL (private mempool endpoint; never a public RPC).
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"
if [[ "${1:-}" == "--broadcast" ]]; then MODE="broadcast"; shift || true; elif [[ "${1:-}" == "--dry-run" ]]; then shift || true; fi

RPC_URL="${POLYGON_RPC_URL:-${RPC_URL:-}}"
[[ -n "$RPC_URL" ]] || { echo "ABORT: set POLYGON_RPC_URL or RPC_URL to a Polygon PoS RPC (chain id 137)" >&2; exit 2; }
[[ -n "${PRIVATE_KEY:-}" ]] || { echo "ABORT: PRIVATE_KEY env var required (read from env only; never commit it)" >&2; exit 2; }

SELL=0x3cD886be588685484528cbF6494729922E4e89c6
KOM=0xC004e2318722EA2b15499D6375905d75Ee5390B8
EXPECTED_CODEHASH=0x8b50ebca9af29cd824bb494fb782ee265d3a7960ce29efecb3616bef4d6fdcce

CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
[[ "$CHAIN_ID" == "137" ]] || { echo "ABORT: RPC chain id $CHAIN_ID != 137 (Polygon PoS)" >&2; exit 2; }

CODEHASH="$(cast keccak "$(cast code "$SELL" --rpc-url "$RPC_URL")")"
[[ "$CODEHASH" == "$EXPECTED_CODEHASH" ]] || { echo "ABORT: implementation codehash changed: $CODEHASH" >&2; exit 2; }
OWNER="$(cast call "$SELL" 'owner()(address)' --rpc-url "$RPC_URL")"
FACTORY="$(cast call "$SELL" 'factory()(address)' --rpc-url "$RPC_URL")"
BAL="$(cast call "$KOM" 'balanceOf(address)(uint256)' "$SELL" --rpc-url "$RPC_URL" | awk '{print $1}')"
ZERO=0x0000000000000000000000000000000000000000
echo "EX-369 preflight: chain=137 codehash=$CODEHASH owner=$OWNER factory=$FACTORY KOM_raw=$BAL"
if [[ "$OWNER" != "$ZERO" || "$FACTORY" != "$ZERO" ]]; then
  echo "ABORT: implementation already initialized (owner/factory non-zero); opportunity closed." >&2
  exit 2
fi
if [[ "$BAL" -lt 3000000000000 ]]; then
  echo "ABORT: implementation KOM balance below 30,000 KOM; opportunity closed." >&2
  exit 2
fi

if [[ "$MODE" == "broadcast" ]]; then
  [[ "${CONFIRM_BROADCAST:-}" == "YES" ]] || { echo "ABORT: live broadcast requires CONFIRM_BROADCAST=YES" >&2; exit 2; }
  [[ "${ACKNOWLEDGE_NO_GO:-}" == "YES_ILLIQUID_EXIT" ]] || { echo "ABORT: verdict is NO-GO (on-chain exit ~\$0.38 for 30,458 KOM). Set ACKNOWLEDGE_NO_GO=YES_ILLIQUID_EXIT to proceed anyway." >&2; exit 2; }
  [[ -n "${PRIVATE_RPC_URL:-}" ]] || { echo "ABORT: live broadcast requires PRIVATE_RPC_URL (Polygon private mempool / bloXroute polygon_private_tx)" >&2; exit 2; }
  PRIV_CHAIN="$(cast chain-id --rpc-url "$PRIVATE_RPC_URL")"
  [[ "$PRIV_CHAIN" == "137" ]] || { echo "ABORT: PRIVATE_RPC_URL chain id $PRIV_CHAIN != 137" >&2; exit 2; }
  echo "LIVE BROADCAST MODE via configured private RPC; keys are not printed."
  DRY_RUN=0 CONFIRM_BROADCAST=YES forge script script/Drain.s.sol:DrainScript --rpc-url "$PRIVATE_RPC_URL" --broadcast -vvvv
else
  echo "DRY-RUN MODE: pinned fork test + script simulation; no transaction will be broadcast."
  forge test --fork-url "$RPC_URL" --fork-block-number 99932000 -vv
  DRY_RUN=1 forge script script/Drain.s.sol:DrainScript --rpc-url "$RPC_URL" -vv
fi
