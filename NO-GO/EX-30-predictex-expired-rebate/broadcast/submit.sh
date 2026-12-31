#!/usr/bin/env bash
# EX-30 broadcast-only wrapper. Requires --broadcast and CONFIRM_BROADCAST=YES_BROADCAST_EX30.
# On live NO-GO state this aborts at the same preflight guard before any signing.
set -euo pipefail
cd "$(dirname "$0")"
if [ "${1:-}" != "--broadcast" ]; then echo "usage: $0 --broadcast  (default dry-run: ./run.sh --dry-run)"; exit 2; fi
: "${CONFIRM_BROADCAST:?ABORT: export CONFIRM_BROADCAST=YES_BROADCAST_EX30}"
: "${PRIVATE_KEY:?ABORT: export PRIVATE_KEY locally (never in a file)}"
exec ./run.sh --broadcast
