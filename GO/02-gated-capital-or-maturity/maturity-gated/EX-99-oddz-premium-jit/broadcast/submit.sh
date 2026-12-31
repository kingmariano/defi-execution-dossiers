#!/usr/bin/env bash
# EX-99 submit wrapper: identical preflight/confirmation gates as run.sh --broadcast.
set -euo pipefail
cd "$(dirname "$0")"
exec ./run.sh --broadcast "$@"
