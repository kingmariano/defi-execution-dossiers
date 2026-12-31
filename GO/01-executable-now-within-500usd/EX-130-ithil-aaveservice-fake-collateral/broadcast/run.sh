#!/usr/bin/env bash
# Compatibility wrapper: delegates to guarded submit.sh (dry-run by default).
set -euo pipefail
cd "$(dirname "$0")"
exec bash ./submit.sh "$@"
