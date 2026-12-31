#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if [ "${CONFIRM_BROADCAST:-}" != "EX-205-CLAIM" ]; then
  echo "REFUSING: set CONFIRM_BROADCAST=EX-205-CLAIM to broadcast. This package is a NO-GO (expected net < \$0.001)." >&2
  exit 2
fi
if [ -z "${PRIVATE_KEY:-}" ]; then
  echo "REFUSING: export PRIVATE_KEY in the environment (never put it in a file)." >&2
  exit 2
fi
RPC_URL="${RPC_URL:-https://rpc.bitkubchain.io}"
export RPC_URL
export PRIVATE_KEY
echo "[EX-205] Preflight dry-run..."
forge script script/Claim.s.sol:Claim --rpc-url "$RPC_URL" --legacy -vv
echo "[EX-205] Broadcasting with env key (chain 96, legacy gas price observed 30 gwei)."
exec forge script script/Claim.s.sol:Claim --rpc-url "$RPC_URL" --legacy --broadcast -vvvv
