#!/usr/bin/env bash
# EX-212 guarded submitter wrapper. Same gates as run.sh:
# default dry-run; --broadcast requires CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX212 and PRIVATE_KEY env.
set -euo pipefail
cd "$(dirname "$0")"
exec ./run.sh "$@"
