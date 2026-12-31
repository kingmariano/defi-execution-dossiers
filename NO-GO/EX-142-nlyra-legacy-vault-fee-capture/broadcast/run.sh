#!/usr/bin/env bash
# EX-142 guarded runner. Dry-run by default; never prints private keys.
set -euo pipefail
cd "$(dirname "$0")"

MODE="${1:---dry-run}"
if [[ "${RPC_URL:-}" == "" ]]; then
  echo "ERROR: set RPC_URL to a Robinhood Chain (chainId 4663) RPC endpoint (value is not stored in files)." >&2
  exit 1
fi

if [[ "$MODE" == "--broadcast" ]]; then
  if [[ "${CONFIRM_BROADCAST:-}" != "YES" ]]; then
    echo "REFUSING broadcast: set CONFIRM_BROADCAST=YES explicitly after reviewing the dry-run." >&2
    exit 2
  fi
  if [[ "${PRIVATE_KEY:-}" == "" ]]; then
    echo "REFUSING broadcast: PRIVATE_KEY is not set in the environment." >&2
    exit 2
  fi
  echo "Broadcasting EX-142 from PRIVATE_KEY address to Robinhood Chain (chainId 4663)." >&2
  forge script script/Exploit142.s.sol:Exploit142 --rpc-url "$RPC_URL" --broadcast -vvvv
else
  if [[ "$MODE" != "--dry-run" ]]; then
    echo "Usage: ./run.sh [--dry-run|--broadcast]" >&2
    exit 64
  fi
  echo "Dry-run EX-142 (no transactions sent; CONFIRM_BROADCAST must be YES to broadcast)." >&2
  forge script script/Exploit142.s.sol:Exploit142 --rpc-url "$RPC_URL" -vvvv
fi
