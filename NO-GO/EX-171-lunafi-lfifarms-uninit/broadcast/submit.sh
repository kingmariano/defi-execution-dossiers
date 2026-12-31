#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

# Guarded broadcast entrypoint for EX-171 (NO-GO; retained for reproducibility).
# Usage: RPC_URL=... PRIVATE_KEY=... CONFIRM_BROADCAST=YES ALLOW_NOGO_BROADCAST=YES [EXPLOITER=...] ./submit.sh [phase1|phase2]
PHASE="${1:-phase1}"
if [[ -z "${RPC_URL:-}" ]]; then
  echo "ABORT: RPC_URL is required (Polygon, chain id 137)." >&2
  exit 1
fi
if [[ -z "${PRIVATE_KEY:-}" ]]; then
  echo "ABORT: PRIVATE_KEY is required in the environment." >&2
  exit 1
fi
if [[ "${CONFIRM_BROADCAST:-}" != "YES" || "${ALLOW_NOGO_BROADCAST:-}" != "YES" ]]; then
  echo "ABORT: set CONFIRM_BROADCAST=YES and ALLOW_NOGO_BROADCAST=YES to acknowledge NO-GO + signing." >&2
  exit 1
fi
if [[ "$PHASE" == "phase2" && -z "${EXPLOITER:-}" ]]; then
  echo "ABORT: phase2 requires EXPLOITER=<deployed helper address>." >&2
  exit 1
fi
exec ./run.sh --broadcast "$PHASE"
