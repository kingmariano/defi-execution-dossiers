#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if [ "${CONFIRM_BROADCAST:-NO}" != "YES" ]; then
  echo "REFUSING: set CONFIRM_BROADCAST=YES only after live victim calldata exists" >&2
  exit 2
fi
if [ -z "${PRIVATE_KEY:-}" ]; then
  echo "REFUSING: PRIVATE_KEY required in env" >&2
  exit 2
fi
if [ -z "${VICTIM_CARD_ID:-}" ] || [ -z "${VICTIM_TO:-}" ] || [ -z "${VICTIM_SIG:-}" ]; then
  echo "REFUSING: VICTIM_CARD_ID/VICTIM_TO/VICTIM_SIG required (observed pending victim redeemCard calldata)" >&2
  exit 2
fi
RPC="${PRIVATE_RPC_URL:-${BASE_RPC_URL:-${RPC_URL:-https://mainnet.base.org}}}"
exec forge script script/BroadcastFrontrun.s.sol:BroadcastFrontrun --rpc-url "$RPC" --broadcast -vvv
