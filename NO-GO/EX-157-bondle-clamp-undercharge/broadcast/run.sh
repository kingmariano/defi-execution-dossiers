#!/usr/bin/env bash
# Compatibility wrapper: delegates to guarded submit.sh (default dry-run).
set -euo pipefail
cd "$(dirname "$0")"
exec bash ./submit.sh "$@"
