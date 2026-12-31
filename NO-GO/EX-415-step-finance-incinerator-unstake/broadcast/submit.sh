#!/usr/bin/env bash
# EX-415 guarded broadcast submission. Refuses unless explicitly confirmed.
set -euo pipefail
cd "$(dirname "$0")"

if [ "${CONFIRM_BROADCAST:-NO}" != "YES" ]; then
  echo "REFUSING: set CONFIRM_BROADCAST=YES only after reading the NO-GO economics in REPORT.md" >&2
  exit 2
fi
if [ -z "${SOLANA_KEYPAIR_PATH:-}" ] && [ -z "${SOLANA_PRIVATE_KEY:-}" ]; then
  echo "REFUSING: SOLANA_KEYPAIR_PATH or SOLANA_PRIVATE_KEY required in env" >&2
  exit 2
fi
exec python3 execute.py --broadcast
