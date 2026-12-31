#!/usr/bin/env bash
# EX-143 phased guarded runner. Dry-run by default; never prints private keys.
set -euo pipefail
cd "$(dirname "$0")"

PHASE="${PHASE:-}"
MODE="${1:---dry-run}"
if [[ "$PHASE" != "deposit" && "$PHASE" != "compound" && "$PHASE" != "withdraw" ]]; then
  echo "ERROR: set PHASE=deposit|compound|withdraw" >&2
  exit 64
fi
if [[ "${RPC_URL:-}" == "" ]]; then
  echo "ERROR: set RPC_URL to a Base mainnet (chainId 8453) RPC endpoint." >&2
  exit 1
fi

if [[ "$MODE" == "--broadcast" ]]; then
  if [[ "${CONFIRM_BROADCAST:-}" != "YES" ]]; then
    echo "REFUSING broadcast: export CONFIRM_BROADCAST=YES explicitly after reviewing the dry-run." >&2
    exit 2
  fi
  if [[ "${PRIVATE_KEY:-}" == "" ]]; then
    echo "REFUSING broadcast: PRIVATE_KEY is not set in the environment." >&2
    exit 2
  fi
  echo "Broadcasting EX-143 phase=${PHASE} on Base (chainId 8453)." >&2
  forge script script/Exploit143.s.sol:Exploit143 --rpc-url "$RPC_URL" --broadcast -vvvv
else
  if [[ "$MODE" != "--dry-run" ]]; then
    echo "Usage: PHASE=deposit|compound|withdraw ./run.sh [--dry-run|--broadcast]" >&2
    exit 64
  fi
  echo "Dry-run EX-143 phase=${PHASE} (no transactions sent)." >&2
  forge script script/Exploit143.s.sol:Exploit143 --rpc-url "$RPC_URL" --sender 0x000000000000000000000000000000000000bEEF -vvvv
fi
