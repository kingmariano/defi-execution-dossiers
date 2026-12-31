#!/usr/bin/env bash
# EX-392 guarded runner. Default = DRY-RUN (no key required, no transaction sent).
set -euo pipefail
cd "$(dirname "$0")"
: "${RPC_URL:?set RPC_URL to an Arbitrum One RPC URL (env var only)}"
: "${VICTIM_CALLDATA:?set VICTIM_CALLDATA to 0x-prefixed withdraw/withdrawWithChange calldata}"
export POOL="${POOL:-0xB3bE18D9264C0F51c1aed3f8823387f3F2Eb15d1}"

if [[ "${CONFIRM_BROADCAST:-0}" == "1" ]]; then
  : "${PRIVATE_KEY:?PRIVATE_KEY must be set in env for broadcast (never passed on CLI)}"
  echo "[GUARD] CONFIRM_BROADCAST=1: broadcasting via RPC_URL (use a private RPC if desired)"
  forge script FrontRunWithdraw.s.sol:FrontRunWithdraw --rpc-url "$RPC_URL" --broadcast -vvvv
else
  : "${RECIPIENT:?set RECIPIENT=0x... (simulation recipient) for dry-run}"
  CONFIRM_BROADCAST=0 forge script FrontRunWithdraw.s.sol:FrontRunWithdraw --rpc-url "$RPC_URL" -vvvv
fi
