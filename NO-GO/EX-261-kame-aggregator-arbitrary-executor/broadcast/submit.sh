#!/usr/bin/env bash
# Guarded broadcast wrapper for EX-261 (NO-GO package).
# Requires RPC_URL, PRIVATE_KEY, CONFIRM_BROADCAST, ACKNOWLEDGE_NO_GO.
set -euo pipefail
cd "$(dirname "$0")"
exec ./run.sh --broadcast
