#!/usr/bin/env bash
# EX-155 Compx Streaming — guarded runner.
# Default: DRY-RUN (no signing, no broadcast).
# Broadcast only with: CONFIRM_BROADCAST=YES ./run.sh --broadcast
set -euo pipefail
cd "$(dirname "$0")"
exec python3 execute_compx.py "$@"
