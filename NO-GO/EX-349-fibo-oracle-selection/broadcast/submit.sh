#!/usr/bin/env bash
# EX-349 wrapper delegating to run.sh --broadcast with identical preflight/double-confirm gates.
set -euo pipefail
cd "$(dirname "$0")"
exec ./run.sh --broadcast
