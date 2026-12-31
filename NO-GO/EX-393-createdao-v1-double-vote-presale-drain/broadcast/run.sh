#!/usr/bin/env bash
# EX-393 guarded runner. Default = DRY-RUN preflight (no key required, no tx sent).
set -euo pipefail
cd "$(dirname "$0")"
: "${RPC_URL:?set RPC_URL to a Base RPC URL (env var only)}"
if [[ "${CONFIRM_BROADCAST:-0}" == "1" ]]; then
  : "${PRIVATE_KEY:?PRIVATE_KEY env var required for broadcast}"
  : "${RECIPIENT:?RECIPIENT env var required (must equal signer)}"
  echo "[GUARD] Phase 1 broadcast (deploy helper + zero-fee Balancer flashloan exploit)"
  forge script CreateDAOExploit.s.sol:CreateDAOExploitScript --rpc-url "$RPC_URL" --broadcast -vvvv
else
  : "${RECIPIENT:?RECIPIENT env var required for dry-run}"
  CONFIRM_BROADCAST=0 forge script CreateDAOExploit.s.sol:CreateDAOExploitScript --rpc-url "$RPC_URL" -vvvv
fi
