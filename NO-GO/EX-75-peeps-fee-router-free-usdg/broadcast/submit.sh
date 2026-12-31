#!/usr/bin/env bash
# EX-75 guarded submitter wrapper (same gates as run.sh: chain 4663, preflight,
# dry-run default, broadcast requires --broadcast + CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX75).
set -euo pipefail
cd "$(dirname "$0")"
exec ./run.sh "$@"
