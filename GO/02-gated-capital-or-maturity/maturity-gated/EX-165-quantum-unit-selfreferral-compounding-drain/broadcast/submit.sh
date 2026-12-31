#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
: "${RPC_URL:=https://bsc-rpc.publicnode.com}"
step="${1:-${STEP:-}}"
if [[ "$step" != "invest" && "$step" != "withdraw" ]]; then
  echo "ABORT: usage: ./submit.sh {invest|withdraw}" >&2
  exit 1
fi
if [[ "${CONFIRM_BROADCAST:-}" != "YES" ]]; then
  echo "ABORT: set CONFIRM_BROADCAST=YES for broadcast." >&2
  exit 1
fi
if [[ "$step" == "withdraw" && "${CONFIRM_MATURITY:-}" != "YES" ]]; then
  echo "ABORT: set CONFIRM_MATURITY=YES for withdraw." >&2
  exit 1
fi
if [[ -z "${PRIVATE_KEY:-}" ]]; then
  echo "ABORT: PRIVATE_KEY env is required (never stored here)." >&2
  exit 1
fi
export FOUNDRY_OUT="${TMPDIR:-/tmp}/ex165-broadcast-out"
export FOUNDRY_CACHE_PATH="${TMPDIR:-/tmp}/ex165-broadcast-cache"
EXECUTE_ONCHAIN=true STEP="$step" forge script script/EX165.s.sol:EX165Script --rpc-url "$RPC_URL" --broadcast -vv
