#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ "${CONFIRM_BROADCAST:-}" != "YES_I_UNDERSTAND_EX283_GO" ]]; then
  echo "Refusing to broadcast: set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX283_GO explicitly after reading REPORT.md."; exit 2
fi
if [[ -z "${TON_MNEMONIC:-}" ]]; then echo "Refusing: set TON_MNEMONIC in env (24 words; never commit)."; exit 2; fi
if [[ -z "${PHASE:-}" || ( "${PHASE}" != "stake" && "${PHASE}" != "claim" && "${PHASE}" != "unstake" ) ]]; then
  echo "Refusing: set PHASE=stake|claim|unstake."; exit 2
fi
exec bash run.sh
