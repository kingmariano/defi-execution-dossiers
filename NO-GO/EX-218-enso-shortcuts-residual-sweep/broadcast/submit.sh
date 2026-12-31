#!/usr/bin/env bash
# Wrapper: all broadcast safety checks live in run.sh (CONFIRM_BROADCAST + ACKNOWLEDGE_NO_GO + PRIVATE_KEY env).
set -euo pipefail
exec "$(dirname "$0")/run.sh" --broadcast "$@"
