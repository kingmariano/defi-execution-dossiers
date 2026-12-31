#!/usr/bin/env bash
# Guarded submit wrapper. Never stores keys or RPC URLs; reads only env vars.
set -euo pipefail
cd "$(dirname "$0")"
if [ "${CONFIRM_BROADCAST:-NO}" != "YES" ]; then
  echo "Refusing: export CONFIRM_BROADCAST=YES, PRIVATE_KEY, RPC_URL, ATTACK_CONTRACT, ROUND, THROUGH, FRONT_IN, TOKEN_OUT." >&2
  exit 1
fi
exec ./run.sh execute
