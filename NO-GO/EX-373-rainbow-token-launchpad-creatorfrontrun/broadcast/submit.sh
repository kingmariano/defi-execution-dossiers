#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ "${CONFIRM_BROADCAST:-}" != "YES_I_UNDERSTAND_EX373_NO_GO" ]]; then
  echo "Refusing to broadcast: NO-GO package. Set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX373_NO_GO only if you have an observed victim pending launch and explicit victim params."
  exit 2
fi
if [[ -z "${PRIVATE_KEY:-}" ]]; then echo "Refusing to broadcast: set PRIVATE_KEY in env (never commit)."; exit 2; fi
if [[ -z "${RPC_URL:-}" ]]; then echo "Refusing to broadcast: set RPC_URL."; exit 2; fi
if [[ -z "${VICTIM_CREATOR:-}" || -z "${VICTIM_TOKEN_NAME:-}" || -z "${VICTIM_TOKEN_SYMBOL:-}" || -z "${VICTIM_TOKEN_SUPPLY:-}" ]]; then
  echo "Refusing to broadcast: VICTIM_CREATOR/VICTIM_TOKEN_NAME/VICTIM_TOKEN_SYMBOL/VICTIM_TOKEN_SUPPLY/VICTIM_TOKEN_TICK/VICTIM_TOKEN_SALT required."
  exit 2
fi
exec bash run.sh
