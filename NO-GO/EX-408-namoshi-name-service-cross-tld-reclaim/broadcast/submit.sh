#!/usr/bin/env bash
# Explicit broadcast wrapper for EX-408. NO-GO: do not run without a verified buyer.
set -euo pipefail
cd "$(dirname "$0")"
exec ./run.sh --broadcast
