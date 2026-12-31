#!/usr/bin/env bash
# EX-359 dry-run wrapper. Delegates to submit.sh --dry-run.
set -euo pipefail
cd "$(dirname "$0")"
exec bash ./submit.sh --dry-run "$@"
