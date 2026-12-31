#!/usr/bin/env bash
# EX-325 dry-run preflight + Osmosis tx simulation. Read-only: no key, no signing, no broadcast.
set -euo pipefail
cd "$(dirname "$0")"
export PYTHONDONTWRITEBYTECODE=1
: "${OSMOSIS_LCD_URL:=https://osmosis-rest.publicnode.com}"
export OSMOSIS_LCD_URL
python3 osmosis_guard.py --dry-run --funds "${PLAY_FUNDS_UOSMO:-1000000}" "$@"
echo "Dry-run complete. No transaction was signed or broadcast."
