#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ "${CONFIRM_BROADCAST:-0}" != "1" ]]; then
  echo "Refusing to broadcast: set CONFIRM_BROADCAST=1 explicitly. Run ./run.sh for dry-run." >&2
  exit 1
fi
: "${FLOW_PRIVATE_KEY:?set FLOW_PRIVATE_KEY}"
: "${FLOW_ADDRESS:?set FLOW_ADDRESS}"
exec ./run.sh
