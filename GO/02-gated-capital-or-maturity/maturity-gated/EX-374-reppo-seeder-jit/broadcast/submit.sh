#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
CONFIRM=YES_I_UNDERSTAND_EX374_RISK
if [[ "${CONFIRM_BROADCAST:-}" != "$CONFIRM" ]]; then
  echo "ABORT: set CONFIRM_BROADCAST=$CONFIRM to broadcast EX-374" >&2; exit 1
fi
if [[ -z "${PRIVATE_KEY:-}" ]]; then
  echo "ABORT: PRIVATE_KEY env required (from your own environment; never stored here)" >&2; exit 2
fi
if [[ -z "${RPC_URL:-}" ]]; then
  echo "ABORT: RPC_URL env required (recommended private Base RPC e.g. https://base.merkle.io or own node)" >&2; exit 3
fi
step="${1:-}"
if [[ "$step" != "seed" && "$step" != "claim" ]]; then
  echo "ABORT: usage: CONFIRM_BROADCAST=$CONFIRM PRIVATE_KEY=... RPC_URL=... ./submit.sh {seed|claim}" >&2; exit 4
fi
exec bash run.sh broadcast "$step"
