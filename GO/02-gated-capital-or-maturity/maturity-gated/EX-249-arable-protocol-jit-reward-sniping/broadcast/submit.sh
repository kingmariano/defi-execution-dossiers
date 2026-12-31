#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ "${CONFIRM_BROADCAST:-}" != "YES_I_UNDERSTAND_EX249_GO_MATURITY_GATED" ]]; then
  echo "Refusing: set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX249_GO_MATURITY_GATED explicitly."; exit 2
fi
if [[ -z "${PRIVATE_KEY:-}" ]]; then echo "Refusing: set PRIVATE_KEY in env (never commit/echo)."; exit 2; fi
if [[ -z "${RPC_URL:-}" ]]; then echo "Refusing: set RPC_URL (trusted/private RPC)."; exit 2; fi
if [[ "${EX249_MODE:-ATTACK}" == "EXIT" && -z "${ARABLE_JIT:-}" ]]; then echo "Refusing: EX249_MODE=EXIT requires ARABLE_JIT=<helper address>."; exit 2; fi
exec bash run.sh
