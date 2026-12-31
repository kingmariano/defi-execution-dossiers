#!/usr/bin/env bash
# EX-58 guarded alternative submit wrapper. Delegates to run.sh --broadcast so
# preflight/chain-id/codehash/owner/LTV/denom and CONFIRM_BROADCAST gates are identical.
set -euo pipefail
cd "$(dirname "$0")"
exec ./run.sh --broadcast
