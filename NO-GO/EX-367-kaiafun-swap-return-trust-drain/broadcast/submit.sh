#!/usr/bin/env bash
# Guarded wrapper: --send maps to --broadcast; same env gates as run.sh.
set -euo pipefail
cd "$(dirname "$0")"
if [ "${1:-}" = "--send" ]; then shift; exec ./run.sh --broadcast "$@"; fi
exec ./run.sh "$@"
