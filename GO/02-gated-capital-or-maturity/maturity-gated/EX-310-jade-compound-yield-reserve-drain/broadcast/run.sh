#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
MODE="dry-run"
if [[ "${1:-}" == "--broadcast" ]]; then MODE="broadcast"; shift; fi
if [[ "$MODE" == "broadcast" ]]; then
  if [[ "${CONFIRM_BROADCAST:-}" != "YES_I_UNDERSTAND" ]]; then
    echo "ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND and provide SOLANA_KEYPAIR_JSON or SOLANA_KEYPAIR_PATH env" >&2; exit 2
  fi
  exec python3 compound_yield_drain.py --broadcast "$@"
else
  exec python3 compound_yield_drain.py "$@"
fi
