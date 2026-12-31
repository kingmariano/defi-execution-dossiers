#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ "${CONFIRM_BROADCAST:-}" != "YES_I_UNDERSTAND_EX354_BROADCAST" ]]; then
  echo "Refusing: set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX354_BROADCAST explicitly (NO-GO package)."; exit 2
fi
if [[ -z "${PRIVATE_KEY:-}" ]]; then echo "Refusing: PRIVATE_KEY env required (never commit)."; exit 2; fi
if [[ -z "${RPC_URL:-}" ]]; then echo "Refusing: RPC_URL env required."; exit 2; fi
if [[ -z "${ACTION:-}" ]]; then echo "Refusing: ACTION env required (deploy|buy|sell)."; exit 2; fi
exec bash run.sh
