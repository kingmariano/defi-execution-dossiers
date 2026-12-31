#!/usr/bin/env bash
# Guarded submission wrapper (EX-167). Default refuses; requires explicit
# CONFIRM_BROADCAST=YES and PRIVATE_KEY from the environment. NO-GO finding:
# net ~$0.15, below $5, and cross-chain exit is uneconomic. Do not submit live.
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
exec ./run.sh --broadcast
