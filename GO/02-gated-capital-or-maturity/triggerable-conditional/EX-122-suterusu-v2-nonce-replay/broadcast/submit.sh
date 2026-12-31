#!/usr/bin/env bash
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [[ "${CONFIRM_BROADCAST:-}" != "I_UNDERSTAND_BROADCAST_OWN_FUNDS" ]]; then
  echo "Refusing: export CONFIRM_BROADCAST=I_UNDERSTAND_BROADCAST_OWN_FUNDS and PRIVATE_KEY/RPC_URL first." >&2
  exit 2
fi
exec "$HERE/run.sh" --broadcast
