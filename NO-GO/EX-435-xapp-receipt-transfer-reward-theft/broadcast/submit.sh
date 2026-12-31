#!/usr/bin/env bash
# EX-435 guarded broadcast submission. Refuses unless explicitly confirmed and chain is live.
set -euo pipefail
cd "$(dirname "$0")"

if [ "${CONFIRM_BROADCAST:-NO}" != "YES" ]; then
  echo "REFUSING: set CONFIRM_BROADCAST=YES only after reading REPORT.md (current verdict NO-GO)" >&2
  exit 2
fi
if [ -z "${PRIVATE_KEY:-}" ]; then
  echo "REFUSING: PRIVATE_KEY required in env" >&2
  exit 2
fi
RPC="${RPC_URL:-}"
if [ -z "$RPC" ]; then
  echo "REFUSING: RPC_URL required in env (current public CrossFi RPC returns HTTP 525)" >&2
  exit 2
fi

CHAIN_ID="$(cast chain-id --rpc-url "$RPC" 2>/dev/null || echo ERR)"
if [ "$CHAIN_ID" != "4158" ]; then
  echo "ABORT: RPC chain id is $CHAIN_ID, expected 4158" >&2
  exit 2
fi
BN="$(cast block-number --rpc-url "$RPC" 2>/dev/null || echo 0)"
TS="$(cast block latest --field timestamp --rpc-url "$RPC" 2>/dev/null || echo 0)"
NOW="$(date +%s)"
if [ "$BN" -le 10748935 ] || [ $((NOW - TS)) -gt "${RPC_MAX_BLOCK_AGE:-120}" ]; then
  echo "ABORT: CrossFi chain is halted/stale (block=$BN age_s=$((NOW - TS))); refusing broadcast" >&2
  exit 3
fi

export CONFIRM_BROADCAST=YES
exec forge script script/XAppExploit.s.sol:XAppExploitScript --rpc-url "$RPC" --broadcast -vvvv
