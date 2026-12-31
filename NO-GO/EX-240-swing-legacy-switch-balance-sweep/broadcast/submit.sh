#!/usr/bin/env bash
# Alias wrapper; live broadcast still requires --broadcast + CONFIRM_BROADCAST=YES + PRIVATE_KEY.
set -euo pipefail
cd "$(dirname "$0")"
exec ./run.sh "$@"
