#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ "${CONFIRM_BROADCAST:-}" != "YES_I_UNDERSTAND_EX248_NO_GO" ]]; then
  echo "Refusing: set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX248_NO_GO explicitly (NO-GO path)."; exit 2
fi
if [[ -z "${PRIVATE_KEY:-}" ]]; then echo "Refusing: set PRIVATE_KEY in env (never commit/echo)."; exit 2; fi
if [[ -z "${RPC_URL:-}" ]]; then echo "Refusing: set RPC_URL (trusted/private RPC)."; exit 2; fi
exec bash run.sh
