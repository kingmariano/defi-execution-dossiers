#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
# Default is dry-run simulation. Broadcasting requires explicit env confirmation and a proof.
if [[ "${1:-}" == "--broadcast" ]]; then
  if [[ "${CONFIRM_BROADCAST:-}" != "YES_I_UNDERSTAND" ]]; then
    echo "ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND, PRIVATE_KEY, ATTACKER, AMOUNT_WEI, EPOCH, PROOF_HEX" >&2; exit 2
  fi
  exec bash run.sh --broadcast
fi
echo "submit.sh: dry-run (simulation only; no transaction sent)"
exec bash run.sh
