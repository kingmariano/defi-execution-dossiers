#!/usr/bin/env bash
# Default read-only dry-run/preflight. No keys needed.
set -euo pipefail
cd "$(dirname "$0")"
exec node prepare_offer.mjs --dry-run "$@"
