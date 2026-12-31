#!/usr/bin/env bash
# Thin wrapper: identical CLI to submit.sh (default is dry-run phase1 simulation).
set -euo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
exec "$DIR/submit.sh" "$@"
