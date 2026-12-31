#!/usr/bin/env bash
# EX-60 direct wrapper: delegates to run.sh --broadcast so all preflight, chain-id, timing,
# epoch/currentPrice, code-size, and confirmation gates are identical.
set -euo pipefail
cd "$(dirname "$0")"
exec ./run.sh --broadcast "$@"
