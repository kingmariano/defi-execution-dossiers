#!/usr/bin/env bash
# EX-62 direct broadcast wrapper. Delegates to run.sh --broadcast so preflight,
# chain-id/codehash/threshold/bps and double-confirm gates are identical.
# Usage: TOKEN_ADDRESS=0x... ACTION=preseed|trigger|finalize|burn|full ./submit.sh
set -euo pipefail
cd "$(dirname "$0")"
exec ./run.sh --broadcast
