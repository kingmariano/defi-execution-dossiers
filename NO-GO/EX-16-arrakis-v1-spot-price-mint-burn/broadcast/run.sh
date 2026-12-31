#!/usr/bin/env bash
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
MODE="dry-run"
FORK_BLOCK="${FORK_BLOCK:-}"
while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) MODE="dry-run"; shift ;;
    --broadcast) MODE="broadcast"; shift ;;
    --fork-block) FORK_BLOCK="$2"; shift 2 ;;
    *) echo "Unknown arg: $1" >&2; exit 2 ;;
  esac
done
if [ -z "${RPC_URL:-}" ]; then echo "ABORT: export RPC_URL (Ethereum mainnet RPC URL, env name only)" >&2; exit 2; fi
CHAIN=$(cast chain-id --rpc-url "$RPC_URL")
if [ "$CHAIN" != "1" ]; then echo "ABORT: chain id $CHAIN != 1 (Ethereum mainnet)" >&2; exit 3; fi
echo "Preflight chain id OK: 1"
if [ "$MODE" = "broadcast" ]; then
  if [ "${CONFIRM_BROADCAST:-}" != "I_UNDERSTAND_SEND_ETH_TX" ]; then
    echo "ABORT: --broadcast requires CONFIRM_BROADCAST=I_UNDERSTAND_SEND_ETH_TX" >&2; exit 3
  fi
  if [ -z "${PRIVATE_KEY:-}" ]; then echo "ABORT: --broadcast requires PRIVATE_KEY env (never on command line)" >&2; exit 3; fi
fi
cd "$HERE"
if [ "$MODE" = "dry-run" ]; then
  echo "DRY-RUN: simulating only (no --broadcast; no key required if PRIVATE_KEY unset)."
  if [ -n "$FORK_BLOCK" ]; then
    forge script script/Exploit.s.sol:ExploitScript --rpc-url "$RPC_URL" --fork-block-number "$FORK_BLOCK" -vvvv
  else
    forge script script/Exploit.s.sol:ExploitScript --rpc-url "$RPC_URL" -vvvv
  fi
  echo "DRY-RUN complete. Live-current state is NO-GO; fork at 25817965 shows historical 2.94 WETH positive control."
else
  forge script script/Exploit.s.sol:ExploitScript --rpc-url "$RPC_URL" --broadcast -vvvv
fi
