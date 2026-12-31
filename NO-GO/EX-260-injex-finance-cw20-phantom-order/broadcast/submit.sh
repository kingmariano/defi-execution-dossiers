#!/usr/bin/env bash
# Guarded broadcast wrapper for EX-260 (NO-GO package; aborts while CW20 escrow is 0).
set -euo pipefail
cd "$(dirname "$0")"
exec ./run.sh --broadcast
