#!/usr/bin/env bash
# Alias wrapper for the guarded EX-292 launcher (NO-GO package).
exec "$(dirname "$0")/run.sh" "$@"
