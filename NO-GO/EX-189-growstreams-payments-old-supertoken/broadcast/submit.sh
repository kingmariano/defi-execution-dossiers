#!/usr/bin/env bash
# Explicit broadcast wrapper — delegates to run.sh --broadcast with the same gates.
set -euo pipefail
exec "$(dirname "$0")/run.sh" --broadcast
