#!/usr/bin/env bash
# EX-341 DevFridge dry-run preflight / guarded executor. Read-only by default.
set -euo pipefail
cd "$(dirname "$0")"
export PYTHONDONTWRITEBYTECODE=1

: "${SOLANA_RPC_URL:=https://api.mainnet-beta.solana.com}"
export SOLANA_RPC_URL

if [[ "${CONFIRM_BROADCAST:-NO}" == "YES" && "${ALLOW_UNPROFITABLE_BROADCAST:-NO}" == "YES" ]]; then
  echo "BROADCAST MODE (explicitly forced): NO-GO finding; only for audit reproduction." >&2
  python3 devfridge_guard.py --broadcast "$@"
else
  echo "DRY-RUN mode: no transaction signed or sent." >&2
  python3 devfridge_guard.py --dry-run "$@"
fi
