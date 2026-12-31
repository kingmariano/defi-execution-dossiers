#!/usr/bin/env bash
# EX-427 submit helper — guarded, read-only by default.
# Avalanche C-Chain has no Flashbots Protect / MEV Blocker bundle relay. There is a public
# validator-oriented RPC/mempool; for privacy use your own node or a private RPC endpoint via
# PRIVATE_RPC_URL (not written here). NO-GO package: prefer not to submit.
set -euo pipefail
cd "$(dirname "$0")"

if [ "${BROADCAST:-no}" != "yes" ]; then
  echo "DRY RUN: submit.sh does nothing unless BROADCAST=yes and CONFIRM_BROADCAST=I_UNDERSTAND_EX427_IS_NO_GO."
  echo "Use run.sh for dry-run simulation. Unsigned transaction templates are in unsigned_txs.json."
  exit 0
fi

if [ "${CONFIRM_BROADCAST:-}" != "I_UNDERSTAND_EX427_IS_NO_GO" ]; then
  echo "ABORT: set CONFIRM_BROADCAST=I_UNDERSTAND_EX427_IS_NO_GO" >&2
  exit 2
fi

: "${RPC_URL:?set RPC_URL (Avalanche C-Chain 43114)}"
: "${PRIVATE_KEY:?set PRIVATE_KEY in env only}"
# Optional private route: set PRIVATE_RPC_URL to an own/dedicated node or private endpoint.
SUBMIT_RPC="${PRIVATE_RPC_URL:-$RPC_URL}"
CHAIN="$(cast chain-id --rpc-url "$SUBMIT_RPC")"
[ "$CHAIN" = "43114" ] || { echo "ABORT wrong chain $CHAIN" >&2; exit 1; }

: "${TO:?set TO from unsigned_txs.json}"
: "${DATA:?set DATA calldata from unsigned_txs.json}"
: "${VALUE_WEI:=0}"

echo "Submitting single guarded tx to chain 43114 via configured RPC (key from env, not printed)."
cast send --rpc-url "$SUBMIT_RPC" --private-key "$PRIVATE_KEY" --value "$VALUE_WEI" "$TO" "$DATA"
