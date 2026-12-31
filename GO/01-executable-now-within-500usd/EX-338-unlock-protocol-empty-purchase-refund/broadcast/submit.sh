#!/usr/bin/env bash
# Guarded broadcast launcher. Requires explicit CONFIRM_BROADCAST=YES.
# Reads PRIVATE_KEY and RPC_URL from environment only. Never prints key material.
set -euo pipefail
cd "$(dirname "$0")"

if [ "${CONFIRM_BROADCAST:-}" != "YES" ]; then
  echo "REFUSING: broadcast requires CONFIRM_BROADCAST=YES" >&2
  exit 1
fi
if [ -z "${PRIVATE_KEY:-}" ]; then
  echo "REFUSING: PRIVATE_KEY env var is required" >&2
  exit 1
fi
if [ -z "${RPC_URL:-}" ]; then
  echo "REFUSING: RPC_URL env var is required (Gnosis chainId 100)" >&2
  exit 1
fi
CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
if [ "$CHAIN_ID" != "100" ]; then
  echo "REFUSING: RPC_URL chain id is $CHAIN_ID, expected 100 (Gnosis)" >&2
  exit 1
fi
# Preflight: abort if the lock no longer has enough BREAD for at least one purchase.
LOCK=0x3448aA0B400d7BBbbc42B8be7063c46592C4aa19
BREAD=0xa555d5344f6FB6c65da19e403Cb4c1eC4a1a5Ee3
BAL="$(cast call "$BREAD" 'balanceOf(address)(uint256)' "$LOCK" --rpc-url "$RPC_URL" | awk '{print $1}')"
REFUND="$(cast call "$LOCK" 'gasRefundValue()(uint256)' --rpc-url "$RPC_URL" | awk '{print $1}')"
if [ "$BAL" -lt "$REFUND" ] || [ "$REFUND" -eq 0 ]; then
  echo "ABORT: lock balance $BAL < gasRefundValue $REFUND (already drained or zero)" >&2
  exit 1
fi
echo "[submit] Preflight OK: lock BREAD balance=$BAL, gasRefundValue=$REFUND; broadcasting with CONFIRM_BROADCAST=YES"
forge script src/DrainScript.s.sol:DrainScript --rpc-url "$RPC_URL" --broadcast -vvvv
