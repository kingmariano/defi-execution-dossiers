#!/usr/bin/env bash
# EX-348 wrapper delegating to run.sh --broadcast so preflight/health/double-confirm gates match.
set -euo pipefail
cd "$(dirname "$0")"
exec ./run.sh --broadcast
