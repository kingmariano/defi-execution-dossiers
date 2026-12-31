#!/usr/bin/env bash
# EX-389 guarded runner. Default mode is dry-run (no key needed, no tx sent).
set -euo pipefail
cd "$(dirname "$0")"
MODE="${1:---dry-run}"
case "$MODE" in
  --dry-run|dry-run)
    RPC="${AVAX_RPC:-https://avalanche-c-chain-rpc.publicnode.com}"
    PIN="${AVAX_PIN:-$(( $(cast block-number --rpc-url "$RPC") - 3 ))}"
    export AVAX_RPC="$RPC" AVAX_PIN="$PIN"
    echo "dry-run fork pin: $PIN"
    forge test --match-path test/ChiknFreshFork.t.sol -vv
    ;;
  --broadcast|broadcast)
    if [ "${CONFIRM_BROADCAST:-}" != "YES" ]; then
      echo "Refusing to broadcast: set CONFIRM_BROADCAST=YES" >&2
      exit 1
    fi
    : "${PRIVATE_KEY:?set PRIVATE_KEY in env}"
    : "${FARM_ADDRESS:?set FARM_ADDRESS}"
    : "${PRIVATE_RPC_URL:?set PRIVATE_RPC_URL (Avalanche C-Chain RPC, e.g. own node/public RPC)}"
    : "${STEP:?set STEP=prime|stake|claim|withdraw}"
    forge script script/Exploit.s.sol:Exploit --rpc-url "$PRIVATE_RPC_URL" --broadcast -vv
    ;;
  *)
    echo "usage: bash run.sh [--dry-run|--broadcast]" >&2
    exit 2
    ;;
esac
