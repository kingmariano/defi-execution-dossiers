#!/usr/bin/env bash
# Compatibility wrapper: delegates to guarded submit.sh.
# Default is DRY-RUN simulation. Live broadcast requires explicit flags + env gates.
set -euo pipefail
cd "$(dirname "$0")"
exec bash ./submit.sh "$@"
