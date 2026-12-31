#!/usr/bin/env bash
# Guarded broadcast wrapper for EX-19. Requires explicit confirm env and --broadcast is implied.
set -euo pipefail
cd "$(dirname "$0")"
if [ "${CONFIRM_BROADCAST:-}" != "YES_EX19_ARBITRUM" ]; then
  echo "ABORT: set CONFIRM_BROADCAST=YES_EX19_ARBITRUM (and export RPC_URL/PRIVATE_KEY) before submit.sh"
  exit 1
fi
ACTION="${1:-full}"
if [ $# -gt 0 ]; then shift; fi
exec ./run.sh "$ACTION" --broadcast "$@"
