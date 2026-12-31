#!/usr/bin/env bash
# Guarded broadcast wrapper for EX-215. Requires --broadcast and explicit confirmation.
set -euo pipefail
cd "$(dirname "$0")"
if [ "${1:-}" != "--broadcast" ]; then echo "usage: CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX215 $0 --broadcast"; exit 2; fi
if [ "${CONFIRM_BROADCAST:-NO}" != "YES_I_UNDERSTAND_EX215" ]; then echo "ABORT: CONFIRM_BROADCAST must be YES_I_UNDERSTAND_EX215"; exit 1; fi
: "${RPC_URL:?set RPC_URL}"
: "${PRIVATE_KEY:?set PRIVATE_KEY in env (never echo)}"
exec ./run.sh --broadcast
