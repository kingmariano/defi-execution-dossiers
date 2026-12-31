#!/usr/bin/env bash
# EX-157 Bondle (Shibarium 109) guarded launcher.
# Default = DRY-RUN (forge simulation, no --broadcast). Live broadcast requires BOTH
# CONFIRM_BROADCAST=YES AND CONFIRM_NO_GO_OVERRIDE=YES (verdict is NO-GO: expected net ~$2.03 < $5).
set -euo pipefail
cd "$(dirname "$0")"
MODE="dry-run"
if [[ "${1:-}" == "--broadcast" ]]; then MODE="broadcast"; shift || true; elif [[ "${1:-}" == "--dry-run" ]]; then shift || true; fi
if [[ "$MODE" == "broadcast" ]]; then
  [[ "${CONFIRM_BROADCAST:-}" == "YES" ]] || { echo "ABORT: live broadcast requires CONFIRM_BROADCAST=YES" >&2; exit 2; }
  [[ "${CONFIRM_NO_GO_OVERRIDE:-}" == "YES" ]] || { echo "ABORT: verdict is NO-GO; requires CONFIRM_NO_GO_OVERRIDE=YES" >&2; exit 2; }
fi
[[ -n "${RPC_URL:-}" ]] || { echo "ABORT: RPC_URL env var required (Shibarium chain id 109)" >&2; exit 2; }
[[ -n "${PRIVATE_KEY:-}" ]] || { echo "ABORT: PRIVATE_KEY env var required for forge sender/simulation (never stored)" >&2; exit 2; }
CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
[[ "$CHAIN_ID" == "109" ]] || { echo "ABORT: RPC_URL chain id is $CHAIN_ID, expected 109" >&2; exit 2; }
if [[ "$MODE" == "broadcast" ]]; then
  echo "LIVE BROADCAST MODE: sending through configured RPC (no private relay verified on Shibarium); keys from env only."
  forge script BroadcastBondle.s.sol --rpc-url "$RPC_URL" --broadcast -vvvv
else
  echo "DRY-RUN MODE: simulating against RPC_URL; no transaction will be broadcast."
  forge script BroadcastBondle.s.sol --rpc-url "$RPC_URL" -vvvv
fi
