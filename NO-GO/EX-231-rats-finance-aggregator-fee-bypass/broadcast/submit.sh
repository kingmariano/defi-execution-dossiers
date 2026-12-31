#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

# Guarded submission wrapper. Default refuses to do anything unless the exact
# confirmation token is present in the environment. Never hard-code keys.
if [[ "${CONFIRM_BROADCAST:-}" != "YES_I_UNDERSTAND_EX231" ]]; then
  echo "ABORT: EX-231 is a NO-GO (own-swap fee avoidance only)."
  echo "If you still want to exercise the package on your own machine, set:"
  echo "  export CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX231"
  echo "  export RPC_URL=<BSC RPC URL>"
  echo "  export PRIVATE_KEY=<your key>"
  echo "  # optional private route: export PRIVATE_RPC_URL=<bloXroute/Merkle/own BSC private RPC>"
  echo "  bash ./submit.sh"
  exit 1
fi
: "${RPC_URL:?set RPC_URL}"
: "${PRIVATE_KEY:?set PRIVATE_KEY}"
exec bash ./run.sh
