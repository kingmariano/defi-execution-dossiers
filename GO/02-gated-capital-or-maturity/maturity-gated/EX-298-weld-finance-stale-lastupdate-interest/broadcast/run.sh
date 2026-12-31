#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
MODE="${1:---dry-run}"
case "$MODE" in
  --dry-run|dry-run)
    : "${KAVA_RPC_URL:=https://evm.kava-rpc.com}"
    export KAVA_RPC="$KAVA_RPC_URL"
    forge test --match-path test/WeldDrainer.t.sol -vv
    ;;
  preage)
    if [ "${CONFIRM_BROADCAST:-}" != "YES" ]; then echo "set CONFIRM_BROADCAST=YES" >&2; exit 1; fi
    : "${PRIVATE_KEY:?set PRIVATE_KEY}"
    : "${RPC_URL:?set RPC_URL}"
    CONFIRM_BROADCAST=YES forge script script/PreAge.s.sol:PreAge --rpc-url "$RPC_URL" --broadcast -vv
    ;;
  execute)
    if [ "${CONFIRM_BROADCAST:-}" != "YES" ]; then echo "set CONFIRM_BROADCAST=YES" >&2; exit 1; fi
    : "${PRIVATE_KEY:?set PRIVATE_KEY}"
    : "${RPC_URL:?set RPC_URL}"
    : "${DRAINER_ADDRESS:?set DRAINER_ADDRESS}"
    : "${RECIPIENT:?set RECIPIENT}"
    CONFIRM_BROADCAST=YES forge script script/Execute.s.sol:Execute --rpc-url "$RPC_URL" --broadcast -vv
    ;;
  *)
    echo "usage: bash run.sh [--dry-run|preage|execute]" >&2
    exit 2
    ;;
esac
