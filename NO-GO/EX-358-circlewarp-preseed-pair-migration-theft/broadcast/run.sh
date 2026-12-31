#!/usr/bin/env bash
# EX-358 CircleWarp (Arc) dry-run wrapper. NEVER broadcasts unless delegate submit.sh --broadcast.
set -euo pipefail
cd "$(dirname "$0")"
exec bash ./submit.sh --dry-run "$@"
