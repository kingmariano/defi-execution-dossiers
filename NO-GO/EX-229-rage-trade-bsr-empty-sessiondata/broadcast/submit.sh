#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ "${1:-}" == "--send" ]]; then
  shift
  exec ./run.sh --broadcast "$@"
fi
exec ./run.sh "$@"
