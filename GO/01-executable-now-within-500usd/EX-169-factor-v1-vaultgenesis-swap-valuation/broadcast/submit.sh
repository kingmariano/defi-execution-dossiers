#!/usr/bin/env bash
# Alias wrapper for the guarded EX-169 launcher.
exec "$(dirname "$0")/run.sh" "$@"
