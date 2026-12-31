#!/usr/bin/env bash
# EX-255 guarded broadcast wrapper. Refuses unless explicit confirmation + env key + RPC.
set -euo pipefail
cd "$(dirname "$0")"
[[ "${CONFIRM_BROADCAST:-}" == "YES_EX255_NO_GO" ]] || {
  echo "Refusing to broadcast: set CONFIRM_BROADCAST=YES_EX255_NO_GO explicitly (NO-GO reproduction only)." >&2
  exit 2
}
[[ -n "${PRIVATE_KEY:-}" ]] || { echo "Refusing to broadcast: set PRIVATE_KEY in env (never commit)." >&2; exit 2; }
[[ -n "${RPC_URL:-}" ]] || { echo "Refusing to broadcast: set RPC_URL in env (dedicated Wanchain RPC recommended)." >&2; exit 2; }
exec bash ./run.sh --broadcast
