#!/usr/bin/env bash
# EX-50 direct cast-send wrapper. Delegates to run.sh --broadcast so preflight,
# chain-id, codehash, settlement-frozen and double-confirm gates are identical.
set -euo pipefail
cd "$(dirname "$0")"
exec ./run.sh --broadcast
