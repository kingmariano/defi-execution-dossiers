#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
EXPECTED_CHAIN_ID=8453
RPC="${RPC_URL:-https://mainnet.base.org}"
ACTUAL_CHAIN_ID="$(cast chain-id --rpc-url "$RPC")"
if [ "$ACTUAL_CHAIN_ID" != "$EXPECTED_CHAIN_ID" ]; then
  echo "ABORT: chain id $ACTUAL_CHAIN_ID != $EXPECTED_CHAIN_ID (Base 8453)" >&2
  exit 1
fi
if [ "${CONFIRM_BROADCAST:-NO}" = "YES" ] && [ "${1:-}" = "--broadcast" ]; then
  : "${PRIVATE_KEY:?set PRIVATE_KEY in env (never passed on command line)}"
  : "${RPC_URL:?set RPC_URL in env for broadcast}"
  echo "BROADCAST CONFIRMED: submitting BaseStonk exploit (NOT RECOMMENDED: net ~\$0.26 < \$5 threshold)."
  forge script script/Exploit.s.sol:ExploitScript --rpc-url "$RPC_URL" --broadcast -vvvv
else
  echo "DRY RUN / simulation only (no --broadcast). Set CONFIRM_BROADCAST=YES and run submit.sh to broadcast."
  if [ -z "${PRIVATE_KEY:-}" ]; then
    PRIVATE_KEY="0x$(python3 -c 'import secrets; print(secrets.token_hex(32))')"
    export PRIVATE_KEY
  fi
  forge script script/Exploit.s.sol:ExploitScript --rpc-url "$RPC" --fork-block-number 77058887 -vvvv
fi
