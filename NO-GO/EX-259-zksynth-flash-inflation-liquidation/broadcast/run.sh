#!/usr/bin/env bash
# EX-259 ZKSynth Arbitrum zero-fee flash-loan liquidation - compatibility wrapper.
# Default is DRY-RUN simulation; broadcast requires explicit env gates in submit.sh.
set -euo pipefail
cd "$(dirname "$0")"
exec bash ./submit.sh "$@"
