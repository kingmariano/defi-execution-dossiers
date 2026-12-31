#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ "${CONFIRM_BROADCAST:-}" != "YES_I_UNDERSTAND_EX372_GO" ]]; then
  echo "Refusing to broadcast: set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX372_GO explicitly."
  exit 2
fi
if [[ -z "${PRIVATE_KEY:-}" ]]; then echo "Refusing to broadcast: set PRIVATE_KEY in env (never commit)."; exit 2; fi
if [[ -z "${RPC_URL:-}" ]]; then echo "Refusing to broadcast: set RPC_URL (trusted/private Robinhood Chain RPC)."; exit 2; fi
exec bash run.sh
