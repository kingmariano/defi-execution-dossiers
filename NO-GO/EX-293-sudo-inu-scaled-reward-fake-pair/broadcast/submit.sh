#!/usr/bin/env bash
# Alias wrapper for the guarded EX-293 launcher (NO-GO package).
exec "$(dirname "$0")/run.sh" "$@"
