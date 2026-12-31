#!/usr/bin/env bash
# EX-432 guarded broadcast wrapper. Usage: CONFIRM_BROADCAST=YES ./submit.sh setup|attack
set -euo pipefail
cd "$(dirname "$0")"
PHASE="${1:-}"
if [ "${CONFIRM_BROADCAST:-NO}" != "YES" ]; then
  echo "REFUSING: set CONFIRM_BROADCAST=YES only after reading ../REPORT.md and preflight" >&2
  exit 2
fi
if [ -z "$PHASE" ]; then echo "usage: ./submit.sh setup|attack" >&2; exit 2; fi
exec ./run.sh --broadcast --phase "$PHASE"
