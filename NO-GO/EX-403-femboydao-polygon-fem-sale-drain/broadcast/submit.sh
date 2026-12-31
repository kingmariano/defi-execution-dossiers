#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ "${CONFIRM_BROADCAST:-}" != "YES_I_UNDERSTAND_EX403_NO_GO" ]]; then
  echo "Refusing to broadcast: set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX403_NO_GO explicitly (NO-GO demo only)."
  exit 2
fi
if [[ -z "${PRIVATE_KEY:-}" ]]; then echo "Refusing to broadcast: set PRIVATE_KEY in env (never commit or echo)."; exit 2; fi
if [[ -z "${RPC_URL:-}" ]]; then echo "Refusing to broadcast: set RPC_URL (prefer bloXroute polygon_private_tx/private RPC)."; exit 2; fi
if [[ -z "${STAGE:-}" || "${STAGE}" == "0" ]]; then echo "Refusing: set STAGE=1..5 (1 setters/deposit/delegate, 2 activate/propose, 3 castVote, 4 queue, 5 execute)."; exit 2; fi
exec bash run.sh
