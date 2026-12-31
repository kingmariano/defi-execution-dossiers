#!/usr/bin/env bash
# Guarded broadcast wrapper for EX-275. Keys from env only; script refuses if gate is closed.
set -euo pipefail
cd "$(dirname "$0")"
if [[ "${CONFIRM_BROADCAST:-}" != "YES" ]]; then
  echo "REFUSING broadcast: export CONFIRM_BROADCAST=YES explicitly after reviewing dry-run." >&2
  exit 2
fi
if [[ -z "${SUI_PRIVATE_KEY:-}" ]]; then
  echo "REFUSING broadcast: SUI_PRIVATE_KEY is not set in the environment." >&2
  exit 2
fi
exec ./run.sh --broadcast
