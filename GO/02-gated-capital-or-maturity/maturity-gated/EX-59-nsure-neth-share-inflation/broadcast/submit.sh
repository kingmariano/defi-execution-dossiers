#!/usr/bin/env bash
# EX-59 direct wrapper: delegates to run.sh --broadcast so all preflight, chain-id,
# codehash, stage, and confirmation gates are identical.
set -euo pipefail
cd "$(dirname "$0")"
exec ./run.sh --broadcast "$@"
