#!/usr/bin/env bash
# Compatibility wrapper: delegates to the guarded submit.sh launcher.
# Default mode is simulation/dry-run; broadcast requires confirmation gates in README.md.
set -euo pipefail
cd "$(dirname "$0")"
exec bash ./submit.sh "$@"
