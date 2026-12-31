#!/usr/bin/env bash
# EX-419 explicit broadcast wrapper. NEVER run without reading README.md and preflight.
# Keys are read from env only; never pass keys on the command line.
set -euo pipefail
cd "$(dirname "$0")"

PHASE="${1:-}"
if [[ "$PHASE" != "stake" && "$PHASE" != "claim" ]]; then
  echo "Usage: CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX419 PRIVATE_KEY=<from env> ./submit.sh stake|claim" >&2
  exit 2
fi
if [[ "${CONFIRM_BROADCAST:-}" != "YES_I_UNDERSTAND_EX419" ]]; then
  echo "ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX419" >&2
  exit 1
fi
: "${PRIVATE_KEY:?set PRIVATE_KEY in env (never in files)}"
: "${BROADCAST_RPC_URL:?set BROADCAST_RPC_URL (e.g. REDACTED or https://rpc.mevblocker.io)}"
BROADCAST_RPC_URL="${BROADCAST_RPC_URL}"
if [[ -z "${READ_RPC_URL:-}" ]]; then
  if [[ -n "${INFURA_API_KEY:-}" ]]; then
    READ_RPC_URL="https://mainnet.infura.io/v3/${INFURA_API_KEY}"
  else
    READ_RPC_URL="https://ethereum-rpc.publicnode.com"
  fi
fi
STAKE_WEI="${STAKE_WEI:-311500000000000000}"
export PRIVATE_KEY CONFIRM_BROADCAST="$CONFIRM_BROADCAST" PHASE="$PHASE" STAKE_WEI

echo "Running read preflight before broadcast..."
READ_RPC_URL="$READ_RPC_URL" ./run.sh --preflight

echo "Broadcasting PHASE=$PHASE via $BROADCAST_RPC_URL (private RPC expected)..."
FOUNDRY_OUT="${TMPDIR:-/tmp}/ex419_forge_out" FOUNDRY_CACHE_PATH="${TMPDIR:-/tmp}/ex419_forge_cache" \
  PHASE="$PHASE" STAKE_WEI="$STAKE_WEI" CONFIRM_BROADCAST="$CONFIRM_BROADCAST" \
  forge script src/EX419Cycle.s.sol:EX419Cycle --rpc-url "$BROADCAST_RPC_URL" --broadcast -vv

if [[ "$PHASE" == "stake" ]]; then
  echo "Stake broadcast complete. Record the DAILY3 lockTime/maturity (stake timestamp + 23,667,687s, about 2027-09-30 for a 2026-12-31 stake)."
  echo "Re-run ./submit.sh claim AFTER lockPeriod elapses (or earlier for a linear partial claim; set MIN_WETH_OUT accordingly)."
else
  echo "Claim+exit broadcast complete. Verify ETH balance/transaction on Etherscan; do not reuse allowances."
fi
