#!/usr/bin/env bash
# Guarded broadcast wrapper for EX-10. Requires CONFIRM=YES, RPC_URL, PRIVATE_KEY.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
[ "${CONFIRM:-NO}" = "YES" ] || { echo "ABORT: export CONFIRM=YES" >&2; exit 2; }
[ -n "${RPC_URL:-}" ] || { echo "ABORT: export RPC_URL" >&2; exit 2; }
[ -n "${PRIVATE_KEY:-}" ] || { echo "ABORT: export PRIVATE_KEY" >&2; exit 2; }
exec "$HERE/run.sh" submit
