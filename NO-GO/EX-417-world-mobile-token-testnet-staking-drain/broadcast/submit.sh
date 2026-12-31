#!/usr/bin/env bash
# EX-417 guarded broadcast submission. Refuses unless explicitly confirmed.
set -euo pipefail
cd "$(dirname "$0")"

if [ "${CONFIRM_BROADCAST:-NO}" != "YES" ]; then
  echo "REFUSING: set CONFIRM_BROADCAST=YES only after reading the NO-GO economics in ../REPORT.md" >&2
  exit 2
fi
if [ -z "${PRIVATE_KEY:-}" ]; then
  echo "REFUSING: PRIVATE_KEY required in env" >&2
  exit 2
fi
exec ./run.sh --broadcast
