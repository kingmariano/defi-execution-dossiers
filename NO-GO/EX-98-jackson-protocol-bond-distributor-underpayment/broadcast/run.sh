#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
MODE="${1:---dry-run}"
if [ ! -d node_modules ]; then
  echo "[setup] installing @mysten/sui locally (node_modules is not committed)"
  npm install --no-audit --no-fund
fi
case "$MODE" in
  --dry-run|dry-run)
    echo "[dry-run] read-only preflight + simulateTransaction; no key needed, nothing signed/broadcast"
    : "${SUI_ADDRESS:?export SUI_ADDRESS=<your Sui address>}"
    node tx.mjs --dry-run
    ;;
  --broadcast|broadcast)
    if [ "${CONFIRM_BROADCAST:-NO}" != "YES" ]; then
      echo "Refusing to broadcast: export CONFIRM_BROADCAST=YES, SUI_PRIVATE_KEY, SUI_GRAPHQL_URL (optional)." >&2; exit 1
    fi
    : "${SUI_PRIVATE_KEY:?export SUI_PRIVATE_KEY (bech32 suiprivkey1...) in your shell; never commit it}"
    echo "[broadcast] submitting zero-payment legacy bond mint (CONFIRM_BROADCAST=YES). Key read from env inside node, never logged."
    node tx.mjs --broadcast
    ;;
  *)
    echo "Usage: $0 [--dry-run|--broadcast]" >&2; exit 2;;
esac
