#!/usr/bin/env bash
# Explicit guarded broadcast wrapper for EX-326 (NO-GO; not recommended).
set -euo pipefail
cd "$(dirname "$0")"
[[ "${CONFIRM_BROADCAST:-}" == "YES_BROADCAST_EX326" ]] || { echo "ABORT: CONFIRM_BROADCAST!=YES_BROADCAST_EX326"; exit 2; }
[[ -n "${PRIVATE_KEY:-}" ]] || { echo "ABORT: PRIVATE_KEY not set"; exit 2; }
exec ./run.sh --broadcast
