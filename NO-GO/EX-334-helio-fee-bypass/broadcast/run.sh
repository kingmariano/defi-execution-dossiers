#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export SOLANA_RPC_URL="${SOLANA_RPC_URL:-https://solana-rpc.publicnode.com}"
CONFIRM="YES_I_UNDERSTAND_EX334_NO_GO"
PYTHON="${PYTHON:-python3}"

echo "== EX-334 Helio P1 fee-bypass (NO-GO; dry-run default) =="
if ! "$PYTHON" -c 'import solders' >/dev/null 2>&1; then
  echo "ABORT: python package 'solders' is required (pip install solders in a venv)."; exit 1
fi
if [[ "${CONFIRM_BROADCAST:-}" == "$CONFIRM" ]]; then
  if [[ -z "${PRIVATE_KEY:-}" ]]; then echo "ABORT: PRIVATE_KEY env var (base58 secret key) required for broadcast"; exit 2; fi
  echo "WARNING: broadcast path will abort unless the key is the stored payment recipient. This is a NO-GO package."
  "$PYTHON" helio_withdraw.py --broadcast
else
  echo "DRY-RUN mode (default): read-only simulateTransaction, sigVerify=false; no signing/broadcast."
  echo "To test the guarded path (expected to abort for non-recipient): CONFIRM_BROADCAST=$CONFIRM PRIVATE_KEY=<env> bash submit.sh"
  "$PYTHON" helio_withdraw.py --dry-run
fi
