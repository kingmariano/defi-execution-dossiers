#!/usr/bin/env bash
set -euo pipefail
# Actual broadcast requires explicit CONFIRM_BROADCAST=YES, PRIVATE_KEY env and a
# private/direct RPC in PRIVATE_RPC_URL. Never prints the key.
DIR="$(cd "$(dirname "$0")" && pwd)"
if [[ "${CONFIRM_BROADCAST:-}" != "YES" ]]; then
  echo "ABORT: set CONFIRM_BROADCAST=YES to broadcast (default is dry-run)." >&2
  exit 1
fi
if [[ -z "${PRIVATE_KEY:-}" || -z "${PRIVATE_RPC_URL:-}" ]]; then
  echo "ABORT: PRIVATE_KEY and PRIVATE_RPC_URL env vars are required." >&2
  exit 1
fi
cd "$DIR"
forge script script/Exploit.s.sol:Exploit --rpc-url "$PRIVATE_RPC_URL" --broadcast --slow --evm-version paris -vvvv
