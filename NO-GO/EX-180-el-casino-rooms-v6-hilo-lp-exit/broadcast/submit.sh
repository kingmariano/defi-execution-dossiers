#!/usr/bin/env bash
# Guarded wrapper for EX-180 staged broadcast; all checks live in run.sh.
set -euo pipefail
cd "$(dirname "$0")"
exec ./run.sh "$@"
