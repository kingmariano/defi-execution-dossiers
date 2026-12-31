#!/usr/bin/env bash
# Explicit broadcast wrapper. Keys only from environment; never store key-bearing URLs/keys in files.
set -euo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [ "${CONFIRM_BROADCAST:-NO}" != "YES" ]; then echo "Refusing: CONFIRM_BROADCAST=YES required" >&2; exit 3; fi
if [ -z "${PRIVATE_KEY:-}" ]; then echo "Refusing: PRIVATE_KEY env required" >&2; exit 3; fi
if [ -z "${STAGE:-}" ] || [ "${STAGE}" = "preview" ]; then echo "Refusing: set STAGE=deploy|attack|claim" >&2; exit 3; fi
if [ -z "${RPC_URL:-}" ]; then echo "Refusing: RPC_URL env required" >&2; exit 3; fi
exec "$DIR/run.sh" --broadcast
