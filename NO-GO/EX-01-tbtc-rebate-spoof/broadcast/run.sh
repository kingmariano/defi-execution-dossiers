#!/usr/bin/env bash
# Compatibility wrapper: delegates to the guarded submit.sh launcher.
# Default mode is simulation/dry-run; broadcast requires the confirmation gates
# documented in README.md and enforced by submit.sh.
set -euo pipefail
cd "$(dirname "$0")"
exec bash ./submit.sh "$@"
