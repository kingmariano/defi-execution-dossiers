#!/usr/bin/env bash
# EX-285 guarded broadcast wrapper (NO-GO audit/reproduction path only).
set -euo pipefail
cd "$(dirname "$0")"
[ "${CONFIRM_BROADCAST:-}" = "YES_EX285_ARB" ] || { echo "ABORT: set CONFIRM_BROADCAST=YES_EX285_ARB (NO-GO verdict; only if you privately own MAY)"; exit 1; }
ACTION="${1:-dry-run}"; shift || true
exec ./run.sh "$ACTION" --broadcast "$@"
