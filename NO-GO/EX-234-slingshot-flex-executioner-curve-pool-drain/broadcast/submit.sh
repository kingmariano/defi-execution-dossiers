#!/usr/bin/env bash
# Explicit broadcast wrapper; requires CONFIRM_BROADCAST + ACKNOWLEDGE_NO_GO + PRIVATE_KEY in env.
set -euo pipefail
cd "$(dirname "$0")"
exec ./run.sh --broadcast "$@"
