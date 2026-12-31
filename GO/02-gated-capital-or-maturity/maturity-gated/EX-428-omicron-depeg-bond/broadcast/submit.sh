#!/usr/bin/env bash
# EX-428 submit helper — guarded, read-only by default.
# Arbitrum One has a single sequencer (FCFS; no public mempool, no Flashbots bundle relay).
# Submit directly to the Arbitrum sequencer RPC (https://arb1.arbitrum.io/rpc) or your own/
# private RPC via PRIVATE_RPC_URL. Timeboost express lane exists for priority auctions; no
# private bundle relay like Flashbots Protect is required/available for a single atomic deposit tx.
set -euo pipefail
cd "$(dirname "$0")"

if [ "${BROADCAST:-no}" != "yes" ]; then
  echo "DRY RUN: submit.sh does nothing unless BROADCAST=yes and CONFIRM_BROADCAST=I_UNDERSTAND_EX428_RISK."
  echo "Use run.sh for dry-run simulation; unsigned transaction templates are in unsigned_txs.json."
  exit 0
fi
if [ "${CONFIRM_BROADCAST:-}" != "I_UNDERSTAND_EX428_RISK" ]; then
  echo "ABORT: set CONFIRM_BROADCAST=I_UNDERSTAND_EX428_RISK" >&2
  exit 2
fi
: "${RPC_URL:?set RPC_URL (Arbitrum One 42161)}"
: "${PRIVATE_KEY:?set PRIVATE_KEY in env only}"
SUBMIT_RPC="${PRIVATE_RPC_URL:-$RPC_URL}"
CHAIN="$(cast chain-id --rpc-url "$SUBMIT_RPC")"
[ "$CHAIN" = "42161" ] || { echo "ABORT wrong chain $CHAIN" >&2; exit 1; }

# Preferred: submit the single atomic script transaction via run.sh. This helper sends one
# pre-built tx only when explicitly confirmed.
: "${TO:?set TO from unsigned_txs.json}"
: "${DATA:?set DATA calldata from unsigned_txs.json}"
: "${VALUE_WEI:=0}"
echo "Submitting single guarded tx to chain 42161 via configured RPC (key from env, not printed)."
cast send --rpc-url "$SUBMIT_RPC" --private-key "$PRIVATE_KEY" --value "$VALUE_WEI" "$TO" "$DATA"
