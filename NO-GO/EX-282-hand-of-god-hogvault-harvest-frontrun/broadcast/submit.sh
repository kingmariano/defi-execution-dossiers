#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ "${CONFIRM_BROADCAST:-}" != "YES_I_UNDERSTAND_EX282_NO_GO" ]]; then
  echo "Refusing to broadcast: set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX282_NO_GO explicitly (NO-GO reproduction only)."; exit 2
fi
if [[ -z "${PRIVATE_KEY:-}" ]]; then echo "Refusing: set PRIVATE_KEY in env (never commit/paste)."; exit 2; fi
if [[ -z "${RPC_URL:-}" ]]; then echo "Refusing: set RPC_URL (Sonic RPC)."; exit 2; fi
exec bash run.sh
