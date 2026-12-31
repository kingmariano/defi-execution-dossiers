#!/usr/bin/env bash
# Default is DRY-RUN: read-only preflight + read-only simulation. Broadcast requires --broadcast AND CONFIRM_BROADCAST=YES.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEPS_DIR="${SILO_DEPS_DIR:-/tmp/silo-tx-deps}"
if [ ! -d "$DEPS_DIR/algosdk" ]; then
  python3 -m pip install --quiet --target "$DEPS_DIR" py-algorand-sdk
fi
export PYTHONPATH="$DEPS_DIR${PYTHONPATH:+:$PYTHONPATH}"
export PYTHONDONTWRITEBYTECODE=1
if [ -z "${ALGOD_URL:-}" ]; then
  echo "ERROR: export ALGOD_URL (your algod endpoint; keep API token in env only)" >&2
  exit 2
fi
exec python3 "$SCRIPT_DIR/claims.py" "$@"
