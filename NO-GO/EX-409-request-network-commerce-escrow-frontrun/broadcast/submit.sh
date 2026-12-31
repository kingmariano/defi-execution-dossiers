#!/usr/bin/env bash
# Explicit broadcast wrapper for EX-409. NO-GO: do not run without a real victim signature.
set -euo pipefail
cd "$(dirname "$0")"
exec ./run.sh --broadcast
