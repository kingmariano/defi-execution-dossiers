#!/usr/bin/env bash
# Guarded submission wrapper (EX-166). Default is refusal unless both
# CONFIRM_BROADCAST=YES and PRIVATE_KEY are supplied from the environment.
# This finding is NO-GO; do not submit except for explicit audit reproduction.
set -euo pipefail
cd "$(dirname "$0")"
if [[ "${CONFIRM_BROADCAST:-NO}" != "YES" ]]; then
  echo "REFUSED: CONFIRM_BROADCAST=YES required for submit.sh" >&2
  exit 1
fi
if [[ -z "${PRIVATE_KEY:-}" ]]; then
  echo "REFUSED: PRIVATE_KEY env var required" >&2
  exit 1
fi
if [[ "${ACTION:-}" != "arm" && "${ACTION:-}" != "exit" ]]; then
  echo "REFUSED: ACTION=arm or ACTION=exit required" >&2
  exit 1
fi
exec ./run.sh --broadcast
