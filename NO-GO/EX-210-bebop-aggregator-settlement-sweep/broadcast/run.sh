#!/usr/bin/env bash
# EX-210 Bebop Aggregator settlement residual sweep (Base chainId 8453).
# Default: read-only fork dry-run (NO broadcast, NO key required).
# Broadcast requires CONFIRM_BROADCAST=YES_BROADCAST_EX-210 + RPC_URL + PRIVATE_KEY and --broadcast.
# This package is NO-GO on economics (net << $5); use only for audit reproduction.
set -euo pipefail
cd "$(dirname "$0")"

EXPECTED_CHAIN_ID=8453
BEBOP=0xbbbbbBB520d69a9775E85b458C58c648259FAD5F
JAM=0xbeb0b0623f66bE8cE162EbDfA2ec543A522F4ea6
MUSE=0x755FdB093C29D3a7e769E7E23bb379E8ABc759d4
PIN_BLOCK="${PIN_BLOCK:-74760000}"
MODE="dry-run"
if [[ "${1:-}" == "--broadcast" ]]; then MODE="broadcast"; elif [[ "${1:-}" == "--dry-run" || -z "${1:-}" ]]; then MODE="dry-run"; else echo "usage: $0 [--dry-run|--broadcast]"; exit 2; fi

if [[ -z "${RPC_URL:-}" ]]; then
  if [[ "$MODE" == "dry-run" ]]; then RPC_URL="https://mainnet.base.org"; else echo "ABORT: set RPC_URL to a Base mainnet RPC." >&2; exit 1; fi
fi
abort(){ echo "ABORT: $*" >&2; exit 1; }

CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
[[ "$CHAIN_ID" == "$EXPECTED_CHAIN_ID" ]] || abort "wrong chain id $CHAIN_ID (expected $EXPECTED_CHAIN_ID)"

if [[ "$MODE" == "dry-run" ]]; then
  BLOCK_ARGS=(--block "$PIN_BLOCK")
else
  BLOCK_ARGS=()
fi
JAM_MUSE="$(cast call "$MUSE" 'balanceOf(address)(uint256)' "$JAM" --rpc-url "$RPC_URL" "${BLOCK_ARGS[@]}" | awk '{print $1}')"
BEBOP_MUSE="$(cast call "$MUSE" 'balanceOf(address)(uint256)' "$BEBOP" --rpc-url "$RPC_URL" "${BLOCK_ARGS[@]}" | awk '{print $1}')"
echo "chain=$CHAIN_ID pin=$PIN_BLOCK jam_MUSE=$JAM_MUSE bebop_MUSE=$BEBOP_MUSE"
[[ "$JAM_MUSE" -gt 0 ]] || abort "JamSettlement MUSE balance is 0 (already swept or wrong state)"
[[ "$BEBOP_MUSE" -gt 0 ]] || abort "BebopSettlement MUSE balance is 0 (already swept or wrong state)"

if [[ "$MODE" == "dry-run" ]]; then
  echo "=== EX-210 DRY RUN (simulation only; no tx broadcast) pin=$PIN_BLOCK ==="
  DRY_RUN=true forge script script/Exploit.s.sol:ExploitScript --fork-url "$RPC_URL" --fork-block-number "$PIN_BLOCK" -vv
  echo "=== EX-210 DRY RUN COMPLETE: no transaction signed or broadcast ==="
else
  [[ "${CONFIRM_BROADCAST:-}" == "YES_BROADCAST_EX-210" ]] || abort "set CONFIRM_BROADCAST=YES_BROADCAST_EX-210 to authorize broadcast"
  [[ -n "${PRIVATE_KEY:-}" ]] || abort "PRIVATE_KEY env required for broadcast (never put it in a file)"
  echo "=== EX-210 BROADCAST chain=$CHAIN_ID (NO-GO economics; audit reproduction only) ==="
  DRY_RUN=false forge script script/Exploit.s.sol:ExploitScript --rpc-url "$RPC_URL" --broadcast -vv
fi
