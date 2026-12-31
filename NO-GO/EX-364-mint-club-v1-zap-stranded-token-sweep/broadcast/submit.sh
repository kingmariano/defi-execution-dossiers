#!/usr/bin/env bash
# EX-364 broadcast wrapper. VERDICT: NO-GO. Same gates as run.sh --broadcast.
set -euo pipefail
cd "$(dirname "$0")"
exec ./run.sh --broadcast
