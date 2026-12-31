#!/usr/bin/env bash
# Alias wrapper for EX-126 guarded launcher; preserves dry-run default.
exec "$(dirname "$0")/run.sh" "$@"
