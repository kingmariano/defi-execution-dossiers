#!/usr/bin/env bash
# EX-418 XANA WXETA re-initialize/mint + USDT drain -- guarded runner.
# Default is READ-ONLY local fork simulation (--dry-run). Broadcast requires
# --broadcast, CONFIRM_BROADCAST=YES, and PRIVATE_KEY in env (never printed/stored).
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"
for arg in "$@"; do
  case "$arg" in
    --dry-run) MODE="dry-run" ;;
    --broadcast) MODE="broadcast" ;;
    *) echo "unknown argument: $arg" >&2; exit 2 ;;
  esac
done

if [ "$MODE" = "broadcast" ]; then
  if [ "${CONFIRM_BROADCAST:-NO}" != "YES" ]; then
    echo "REFUSING: broadcast requires CONFIRM_BROADCAST=YES (read ../REPORT.md: NO-GO, gross \$0.0354)" >&2
    exit 2
  fi
  if [ -z "${PRIVATE_KEY:-}" ]; then
    echo "REFUSING: broadcast requires PRIVATE_KEY in env" >&2
    exit 2
  fi
  # Ethereum mainnet private submission by default (Flashbots Protect).
  RPC="${PRIVATE_MEMPOOL_RPC:-REDACTED}"
else
  RPC="${ETH_RPC:-https://ethereum-rpc.publicnode.com}"
fi

CHAIN_ID="$(cast chain-id --rpc-url "$RPC")"
if [ "$CHAIN_ID" != "1" ]; then
  echo "ABORT: RPC chain id is $CHAIN_ID, expected 1 (Ethereum)" >&2
  exit 2
fi

ARGS=(--rpc-url "$RPC")
if [ -n "${FORK_BLOCK:-}" ]; then
  ARGS+=(--fork-block-number "$FORK_BLOCK")
fi

if [ "$MODE" = "broadcast" ]; then
  export CONFIRM_BROADCAST=YES
  exec forge script script/XetaExploit.s.sol:XetaExploit "${ARGS[@]}" --broadcast -vv
else
  export CONFIRM_BROADCAST=NO
  exec forge script script/XetaExploit.s.sol:XetaExploit "${ARGS[@]}" -vv
fi
