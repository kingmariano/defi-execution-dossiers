#!/usr/bin/env bash
set -euo pipefail
: "${NEUTRON_LCD_URL:=https://neutron-api.polkachu.com}"
export NEUTRON_LCD_URL
cd "$(dirname "$0")"
if [ "${CONFIRM_BROADCAST:-NO}" != "YES" ]; then
  for a in "$@"; do
    if [ "$a" = "--broadcast" ]; then
      echo "ABORT: --broadcast requires CONFIRM_BROADCAST=YES" >&2
      exit 1
    fi
  done
fi
echo "EX-344 Neutron helper: mode=${1:-check} (dry-run unless --broadcast + CONFIRM_BROADCAST=YES)"
exec python3 neutron_attack.py "$@"
