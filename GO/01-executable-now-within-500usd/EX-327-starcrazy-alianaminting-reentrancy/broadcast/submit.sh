#!/usr/bin/env bash
# Explicit guarded broadcast wrapper for EX-327.
set -euo pipefail
cd "$(dirname "$0")"
[[ "${CONFIRM_BROADCAST:-}" == "YES_BROADCAST_EX327" ]] || { echo "ABORT: CONFIRM_BROADCAST!=YES_BROADCAST_EX327"; exit 2; }
[[ -n "${PRIVATE_KEY:-}" ]] || { echo "ABORT: PRIVATE_KEY not set"; exit 2; }
exec ./run.sh --broadcast "$@"
