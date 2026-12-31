#!/usr/bin/env bash
# Explicit broadcast entrypoint: requires CONFIRM_BROADCAST + PRIVATE_KEY + RPC_URL.
set -euo pipefail
cd "$(dirname "$0")"
[[ "${CONFIRM_BROADCAST:-}" == "YES_I_UNDERSTAND_EX226_NO_GO" ]] || { echo "ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX226_NO_GO" >&2; exit 2; }
[[ -n "${PRIVATE_KEY:-}" ]] || { echo "ABORT: PRIVATE_KEY env required" >&2; exit 2; }
[[ -n "${RPC_URL:-}" ]] || { echo "ABORT: RPC_URL env required" >&2; exit 2; }
exec ./run.sh --broadcast "$@"
