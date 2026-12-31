#!/usr/bin/env bash
# EX-120 submit wrapper: identical preflight/confirmation gates to run.sh --broadcast.
set -euo pipefail
cd "$(dirname "$0")"
exec ./run.sh --broadcast "$@"
