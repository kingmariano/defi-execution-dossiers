#!/usr/bin/env bash
# EX-414 guarded broadcast submission. Refuses unless explicitly confirmed.
set -euo pipefail
cd "$(dirname "$0")"

if [ "${CONFIRM_BROADCAST:-NO}" != "YES" ]; then
  echo "REFUSING: set CONFIRM_BROADCAST=YES only after reading the NO-GO economics in REPORT.md" >&2
  exit 2
fi
if [ -z "${PRIVATE_KEY:-}" ]; then
  echo "REFUSING: PRIVATE_KEY required in env" >&2
  exit 2
fi
RPC="${AVAX_RPC_URL:-${AVAX_RPC:-https://avalanche-c-chain-rpc.publicnode.com}}"
CHAIN_ID="$(cast chain-id --rpc-url "$RPC")"
if [ "$CHAIN_ID" != "43114" ]; then
  echo "ABORT: RPC chain id is $CHAIN_ID, expected 43114" >&2
  exit 2
fi
export CONFIRM_BROADCAST=YES
exec forge script script/StepAppExploit.s.sol:StepAppExploit --rpc-url "$RPC" --broadcast -vvv
