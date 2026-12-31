#!/usr/bin/env bash
set -euo pipefail
# Explicit guarded submit wrapper. Refuses to broadcast without CONFIRM_BROADCAST=YES.
: "${CONFIRM_BROADCAST:?Set CONFIRM_BROADCAST=YES only after dry-run review}"
if [ "$CONFIRM_BROADCAST" != "YES" ]; then echo "ABORT: CONFIRM_BROADCAST must equal YES" >&2; exit 1; fi
exec "$(dirname "$0")/run.sh"
