#!/usr/bin/env bash
# EX-388 guarded runner. Default mode is dry-run (no key needed, no tx sent).
set -euo pipefail
cd "$(dirname "$0")"
MODE="${1:---dry-run}"
case "$MODE" in
  --dry-run|dry-run)
    export BASE_RPC="${BASE_RPC:-https://base-rpc.publicnode.com}"
    export BSC_RPC="${BSC_RPC:-https://bsc-rpc.publicnode.com}"
    export ETHEREUM_RPC="${ETHEREUM_RPC:-https://ethereum-rpc.publicnode.com}"
    forge test --match-path test/BloomFreshFork.t.sol -vv
    ;;
  --broadcast|broadcast)
    if [ "${CONFIRM_BROADCAST:-}" != "YES" ]; then
      echo "Refusing to broadcast: set CONFIRM_BROADCAST=YES" >&2
      exit 1
    fi
    : "${PRIVATE_KEY:?set PRIVATE_KEY in env}"
    : "${TARGET_CHAIN_ID:?set TARGET_CHAIN_ID (8453 Base or 56 BSC)}"
    : "${TARGET_ROUTER:?set TARGET_ROUTER address}"
    : "${PRIVATE_RPC_URL:?set PRIVATE_RPC_URL (Base sequencer RPC or bloXroute/48Club BSC private RPC)}"
    forge script script/Exploit.s.sol:Exploit --rpc-url "$PRIVATE_RPC_URL" --broadcast -vv
    ;;
  *)
    echo "usage: bash run.sh [--dry-run|--broadcast]" >&2
    exit 2
    ;;
esac
