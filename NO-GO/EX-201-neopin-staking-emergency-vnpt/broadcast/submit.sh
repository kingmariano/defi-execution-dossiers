#!/usr/bin/env bash
# Alias wrapper; broadcast still requires CONFIRM_BROADCAST=YES and --broadcast.
set -euo pipefail
cd "$(dirname "$0")"
exec ./run.sh "$@"
