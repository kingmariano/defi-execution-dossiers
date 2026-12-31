#!/usr/bin/env bash
# Alias wrapper: delegates all preflight, chain-id, codehash, swapTarget, balances and double confirmation to run.sh --broadcast.
set -euo pipefail
cd "$(dirname "$0")"
exec ./run.sh --broadcast
