#!/usr/bin/env bash
# Wrapper: all broadcast safety checks live in run.sh.
set -euo pipefail
exec "$(dirname "$0")/run.sh" --broadcast "$@"
