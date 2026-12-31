#!/usr/bin/env bash
# Reti Pooling residual-reward capture - guarded launcher.
# Default is DRY-RUN (simulation only). Broadcast requires:
#   --broadcast  AND  CONFIRM_BROADCAST=I_UNDERSTAND_ALGORAND_MAINNET  AND ALGORAND_MNEMONIC set.
set -euo pipefail
cd "$(dirname "$0")"

if ! python3 -c 'import algosdk' >/dev/null 2>&1; then
  echo "ERROR: python package algosdk is required. Install with: pip install algosdk" >&2
  exit 1
fi

STEP="${1:-status}"
if [[ "$STEP" == --* ]]; then STEP="status"; else shift || true; fi
ARGS=("$@")

BROADCAST=0
for a in "${ARGS[@]:-}"; do
  if [[ "$a" == "--broadcast" ]]; then BROADCAST=1; fi
done

if [[ "$BROADCAST" == "1" ]]; then
  if [[ "${CONFIRM_BROADCAST:-}" != "I_UNDERSTAND_ALGORAND_MAINNET" ]]; then
    echo "ABORT: live broadcast requires CONFIRM_BROADCAST=I_UNDERSTAND_ALGORAND_MAINNET" >&2
    exit 2
  fi
  if [[ -z "${ALGORAND_MNEMONIC:-}" ]]; then
    echo "ABORT: live broadcast requires ALGORAND_MNEMONIC in the environment (never in a file)" >&2
    exit 2
  fi
  echo "LIVE BROADCAST MODE: chain identity, code hashes and all preconditions will be re-checked by reti_stake.py before signing."
else
  echo "DRY-RUN MODE (default): no transaction will be signed or broadcast."
fi

exec python3 reti_stake.py --step "$STEP" "${ARGS[@]}"
