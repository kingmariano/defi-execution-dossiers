#!/usr/bin/env bash
# Compatibility wrapper: delegates to the guarded submit.sh launcher.
set -euo pipefail
cd "$(dirname "$0")"
exec bash ./submit.sh "$@"
