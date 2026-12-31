#!/usr/bin/env bash
# EX-317 explicit broadcast wrapper. Default = dynamic EOA loop (timing-correct next-block expect).
# Set METHOD=foundry PHASE=summon|roll EXPECT=... TOKEN_ID=... to use the Foundry script instead.
set -euo pipefail
cd "$(dirname "$0")"
if [[ "${CONFIRM_BROADCAST:-}" != "YES" ]]; then
  echo "REFUSING submit: export CONFIRM_BROADCAST=YES after completing dry-run." >&2
  exit 2
fi
if [[ "${PRIVATE_KEY:-}" == "" || "${RPC_URL:-}" == "" ]]; then
  echo "REFUSING submit: PRIVATE_KEY and RPC_URL must be set in env." >&2
  exit 2
fi
if [[ "${METHOD:-dynamic}" == "foundry" ]]; then
  if [[ "${PHASE:-}" == "" ]]; then echo "REFUSING: set PHASE=summon|roll for METHOD=foundry" >&2; exit 2; fi
  exec ./run.sh --broadcast
else
  exec python3 attack_eoa.py --broadcast
fi
