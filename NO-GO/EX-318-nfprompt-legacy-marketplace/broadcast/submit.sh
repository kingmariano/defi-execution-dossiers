#!/usr/bin/env bash
# Explicit broadcast wrapper. Delegates all preflight and NO-GO double gates to run.sh.
set -euo pipefail
cd "$(dirname "$0")"
exec ./run.sh --broadcast
