#!/usr/bin/env bash
# Default read-only dry-run. No keys needed.
set -euo pipefail
cd "$(dirname "$0")"
exec python3 dsx_takeover.py --dry-run "$@"
