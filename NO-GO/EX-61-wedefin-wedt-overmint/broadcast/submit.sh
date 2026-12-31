#!/usr/bin/env bash
# EX-61 direct broadcast wrapper. Delegates to run.sh --broadcast so preflight,
# chain-id/codehash/stale-state and double-confirm gates are identical.
# Usage: ACTION=setup|deposit|rank|extract ./submit.sh
set -euo pipefail
cd "$(dirname "$0")"
exec ./run.sh --broadcast
