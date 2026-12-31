#!/usr/bin/env bash
# EX-250 DeFiChain overflow — NO-GO audit package.
# Default: read-only dry-run (no key needed, no signing, no broadcast).
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MODE="${1:---dry-run}"
if [[ "$MODE" == "--broadcast" ]]; then
  echo "== EX-250 broadcast requested (NOT RECOMMENDED: NO-GO). Requires env confirmation."
  if [[ "${CONFIRM_BROADCAST:-}" != "YES_BROADCAST_EX-250" ]]; then
    echo "ABORT: set CONFIRM_BROADCAST=YES_BROADCAST_EX-250 (and DEFICHAIN_PRIVATE_KEY, DEFICHAIN_RPC_URL + UTXO env vars; NO-GO)" >&2
    exit 1
  fi
  PYTHONDONTWRITEBYTECODE=1 python3 "$HERE/preflight.py"
  PYTHONDONTWRITEBYTECODE=1 python3 "$HERE/exploit_dfichain.py" --broadcast
  exit 0
fi
echo "== EX-250 dry-run: read-only preflight"
PYTHONDONTWRITEBYTECODE=1 python3 "$HERE/preflight.py"
echo "== EX-250 dry-run: reproduce mainnet overflow payload with local builder"
cd "$HERE"
PYTHONDONTWRITEBYTECODE=1 python3 exploit_dfichain.py --dry-run
echo "== dry-run complete. NO-GO: mint is live but exit is blocked/zero realizable value; do not broadcast for profit."
