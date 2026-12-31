#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
EXPECTED_CHAIN_ID=6001
if [ "${CONFIRM_BROADCAST:-NO}" = "YES" ] && [ "${1:-}" = "--broadcast" ]; then
  : "${RPC_URL:?set RPC_URL to BounceBit RPC (env name only)}"
  : "${PRIVATE_KEY:?set PRIVATE_KEY in env (never passed on command line)}"
  ACTUAL_CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
  if [ "$ACTUAL_CHAIN_ID" != "$EXPECTED_CHAIN_ID" ]; then
    echo "ABORT: chain id $ACTUAL_CHAIN_ID != 6001" >&2
    exit 1
  fi
  echo "BROADCAST CONFIRMED: attempting BounceBit chain (KNOWN PERMANENTLY HALTED — tx cannot be included)."
  forge script script/Attack.s.sol:AttackScript --rpc-url "$RPC_URL" --broadcast -vvvv
else
  echo "DRY RUN / local exact-snapshot replay only (BounceBit Chain is permanently halted; no broadcast possible)."
  forge test --match-contract BabyBoomSnapshotTest -vv
fi
