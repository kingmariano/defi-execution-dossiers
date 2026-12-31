#!/usr/bin/env bash
# EX-325 guarded broadcaster. Refuses by default; requires CONFIRM_BROADCAST=YES,
# OSMOSIS_MNEMONIC from env, and ALLOW_NO_GO_OVERRIDE=YES because live economics is NO-GO.
set -euo pipefail
cd "$(dirname "$0")"
export PYTHONDONTWRITEBYTECODE=1
: "${OSMOSIS_LCD_URL:=https://osmosis-rest.publicnode.com}"
export OSMOSIS_LCD_URL
python3 osmosis_guard.py --broadcast --funds "${PLAY_FUNDS_UOSMO:-1000000}" "$@"
