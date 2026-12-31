#!/usr/bin/env bash
# Alias wrapper for EX-82 guarded launcher.
exec "$(dirname "$0")/run.sh" "$@"
