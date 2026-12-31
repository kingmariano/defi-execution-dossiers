#!/usr/bin/env bash
# Wrapper: delegates to guarded submit.sh. Default is simulation/dry-run.
set -euo pipefail
cd "$(dirname "$0")"
exec bash ./submit.sh "$@"
