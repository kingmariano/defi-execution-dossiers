#!/usr/bin/env bash
# Alias wrapper for EX-113 guarded launcher.
exec "$(dirname "$0")/run.sh" "$@"
