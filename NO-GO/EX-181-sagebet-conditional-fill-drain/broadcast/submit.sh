#!/usr/bin/env bash
# Guarded wrapper for EX-181 broadcast; all checks live in run.sh.
set -euo pipefail
cd "$(dirname "$0")"
exec ./run.sh "$@"
