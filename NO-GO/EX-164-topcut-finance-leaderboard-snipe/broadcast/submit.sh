#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
: "${RPC_URL:=https://arb1.arbitrum.io/rpc}"
if [[ "${CONFIRM_BROADCAST:-}" != "YES" ]]; then
  echo "ABORT: set CONFIRM_BROADCAST=YES for broadcast." >&2
  exit 1
fi
if [[ "${CONFIRM_NO_GO_OVERRIDE:-}" != "YES" ]]; then
  echo "ABORT: EX-164 is NO-GO; set CONFIRM_NO_GO_OVERRIDE=YES to override." >&2
  exit 1
fi
if [[ -z "${PRIVATE_KEY:-}" ]]; then
  echo "ABORT: PRIVATE_KEY env is required (never stored here)." >&2
  exit 1
fi
export FOUNDRY_OUT="${TMPDIR:-/tmp}/ex164-broadcast-out"
export FOUNDRY_CACHE_PATH="${TMPDIR:-/tmp}/ex164-broadcast-cache"
EXECUTE_ONCHAIN=true forge script script/EX164.s.sol:EX164Script --rpc-url "$RPC_URL" --broadcast -vv
