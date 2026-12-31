#!/usr/bin/env bash
# Compatibility wrapper: delegates to guarded submit.sh. Default = DRY-RUN simulation.
set -euo pipefail
cd "$(dirname "$0")"
exec bash ./submit.sh "$@"
