#!/usr/bin/env bash
# EX-56 submit wrapper: delegates to run.sh --broadcast with identical preflight and
# dual confirmation gates (CONFIRM_BROADCAST + ACKNOWLEDGE_NO_GO).
set -euo pipefail
cd "$(dirname "$0")"
exec ./run.sh --broadcast
