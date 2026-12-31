#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
: "${UNICHAIN_RPC:?Set UNICHAIN_RPC to the Unichain RPC URL (env only)}"
MODE="${1:---dry-run}"
if [[ "$MODE" != "--dry-run" ]]; then
  echo "usage: ./run.sh [--dry-run]" >&2
  exit 2
fi
if [[ "${CONFIRM_BROADCAST:-NO}" == "YES" ]]; then
  echo "Refusing: run.sh is dry-run only; use submit.sh with explicit env confirmations." >&2
  exit 1
fi
# Dry-run simulation only: no key is read or required.
forge script script/EX380.s.sol:EX380 --rpc-url "$UNICHAIN_RPC" -vv
