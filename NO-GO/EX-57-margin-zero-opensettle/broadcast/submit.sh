#!/usr/bin/env bash
# EX-57 direct guarded submit wrapper. Delegates to run.sh --broadcast so all
# preflight, chain-id, codehash, balance and CONFIRM_BROADCAST gates are identical.
set -euo pipefail
cd "$(dirname "$0")"
exec ./run.sh --broadcast
