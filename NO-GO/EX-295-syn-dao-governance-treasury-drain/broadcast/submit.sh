#!/usr/bin/env bash
# EX-295 Syn DAO governance+treasury drain - guarded launcher (Arc mainnet chain 5042).
# Default = DRY-RUN (forge simulation, no broadcast). Broadcast requires --broadcast AND CONFIRM_BROADCAST=YES.
# NO-GO package: gross drain is 0.33 USDC (< $5) and requires ~2 days of waits; do not broadcast blindly.
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"
if [[ "${1:-}" == "--broadcast" ]]; then MODE="broadcast"; shift || true; elif [[ "${1:-}" == "--dry-run" ]]; then shift || true; fi
if [[ "${1:-}" == "--stage" ]]; then export STAGE="${2:?--stage needs 1|2|3}"; shift 2 || true; fi
[[ -n "${STAGE:-}" ]] || { echo "ABORT: set STAGE=1|2|3 (or pass --stage N)" >&2; exit 2; }
case "$STAGE" in 1|2|3) ;; *) echo "ABORT: STAGE must be 1, 2 or 3" >&2; exit 2;; esac

if [[ "$MODE" == "broadcast" ]]; then
  [[ "${CONFIRM_BROADCAST:-}" == "YES" ]] || { echo "ABORT: live broadcast requires CONFIRM_BROADCAST=YES" >&2; exit 2; }
fi
[[ -n "${PRIVATE_KEY:-}" ]] || { echo "ABORT: PRIVATE_KEY env var required (never commit it)" >&2; exit 2; }
[[ -n "${RPC_URL:-}" ]] || { echo "ABORT: RPC_URL env var required" >&2; exit 2; }

CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
[[ "$CHAIN_ID" == "5042" ]] || { echo "ABORT: RPC_URL chain id is $CHAIN_ID, expected 5042 (Arc mainnet)" >&2; exit 2; }
TREASURY=0x8205e9782Fe54fD2aaD895b436B695db169F3d7B
PAUSED="$(cast call $TREASURY 'paused()(bool)' --rpc-url "$RPC_URL" | awk '{print $1}')"
[[ "$PAUSED" == "false" ]] || { echo "ABORT: Treasury is paused ($PAUSED)" >&2; exit 2; }
BAL="$(cast call $TREASURY 'usdcBalance()(uint256)' --rpc-url "$RPC_URL" | awk '{print $1}')"
echo "Preflight: chain=5042 STAGE=$STAGE Treasury.usdcBalance=$BAL micro-USDC (gross $0.33; below $5 GO threshold)"

if [[ "$MODE" == "broadcast" ]]; then
  # No established private mempool relay for Arc mainnet found. Use direct RPC (or optional PRIVATE_RPC_URL if you operate one).
  TARGET_RPC="${PRIVATE_RPC_URL:-$RPC_URL}"
  [[ "$(cast chain-id --rpc-url "$TARGET_RPC")" == "5042" ]] || { echo "ABORT: private RPC chain id != 5042" >&2; exit 2; }
  echo "LIVE BROADCAST MODE (NO-GO: dust profit): sending stage $STAGE directly; Arc has no verified private relay; no keys printed."
  forge script script/SynDaoDrain.s.sol:SynDaoDrain --rpc-url "$TARGET_RPC" --broadcast -vvvv
else
  echo "DRY-RUN MODE: simulating stage $STAGE on RPC_URL; no transaction will be broadcast."
  forge script script/SynDaoDrain.s.sol:SynDaoDrain --rpc-url "$RPC_URL" -vvvv
fi
