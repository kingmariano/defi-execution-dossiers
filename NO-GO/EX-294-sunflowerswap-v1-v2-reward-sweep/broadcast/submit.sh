#!/usr/bin/env bash
# EX-294 SunflowerSwap V1->V2 reward sweep - guarded launcher (Ethereum mainnet).
# Default = DRY-RUN (forge simulation, no broadcast).
# Broadcast requires --broadcast AND CONFIRM_BROADCAST=YES AND PRIVATE_RPC_URL.
# NO-GO package: live bots already sweep V2 SFR every ~41-125 blocks; do not broadcast blindly.
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"
if [[ "${1:-}" == "--broadcast" ]]; then MODE="broadcast"; shift || true; elif [[ "${1:-}" == "--dry-run" ]]; then shift || true; fi
if [[ "$MODE" == "broadcast" ]]; then
  [[ "${CONFIRM_BROADCAST:-}" == "YES" ]] || { echo "ABORT: live broadcast requires CONFIRM_BROADCAST=YES" >&2; exit 2; }
  [[ -n "${PRIVATE_RPC_URL:-}" ]] || { echo "ABORT: live broadcast requires PRIVATE_RPC_URL (Flashbots Protect / MEV Blocker)" >&2; exit 2; }
fi
[[ -n "${PRIVATE_KEY:-}" ]] || { echo "ABORT: PRIVATE_KEY env var required (never commit it)" >&2; exit 2; }
[[ -n "${RPC_URL:-}" ]] || { echo "ABORT: RPC_URL env var required for read/simulation" >&2; exit 2; }

CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
[[ "$CHAIN_ID" == "1" ]] || { echo "ABORT: RPC_URL chain id is $CHAIN_ID, expected 1" >&2; exit 2; }

V2=0x8E678b655A6b6e7f31747557a6a90A529B67A990
V1=0x85FfB40D73759E7268C1ddE27E02AdC53BeE6873
SFR=0x8ab98C28295Ea3BD2DB6aC8b3CA57A625C054BD1
PCC=0xed6b0dC3AA8dE5908aB857a70Cb2Ff657d9b6C5d
[[ "$(cast code $V2 --rpc-url "$RPC_URL" | wc -c)" -gt 10 ]] || { echo "ABORT: V2 has no code" >&2; exit 2; }
[[ "$(cast code $V1 --rpc-url "$RPC_URL" | wc -c)" -gt 10 ]] || { echo "ABORT: V1 has no code" >&2; exit 2; }
[[ "$(cast call $V2 'poolLength()(uint256)' --rpc-url "$RPC_URL" | awk '{print $1}')" == "9" ]] || { echo "ABORT: unexpected V2 poolLength" >&2; exit 2; }
SFR_MC="$(cast call $SFR 'balanceOf(address)(uint256)' $V2 --rpc-url "$RPC_URL" | awk '{print $1}')"
echo "Preflight: chain=1 V2=$V2 V1=$V1 SFR.balanceOf(V2)=$SFR_MC (bots sweep ~every 41-125 blocks; expected net negative now)"

if [[ "$MODE" == "broadcast" ]]; then
  PRIV_CHAIN="$(cast chain-id --rpc-url "$PRIVATE_RPC_URL")"
  [[ "$PRIV_CHAIN" == "1" ]] || { echo "ABORT: PRIVATE_RPC_URL chain id $PRIV_CHAIN != 1" >&2; exit 2; }
  echo "LIVE BROADCAST MODE (NO-GO: not recommended, competing bots): sending via private RPC; no keys printed."
  forge script script/Sweep294.s.sol:Sweep294 --rpc-url "$PRIVATE_RPC_URL" --broadcast -vvvv
else
  echo "DRY-RUN MODE: simulating on RPC_URL; no transaction will be broadcast."
  forge script script/Sweep294.s.sol:Sweep294 --rpc-url "$RPC_URL" -vvvv
fi
