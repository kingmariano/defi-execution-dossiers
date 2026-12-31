#!/usr/bin/env bash
# Alias wrapper for EX-112 guarded launcher.
exec "$(dirname "$0")/run.sh" "$@"
