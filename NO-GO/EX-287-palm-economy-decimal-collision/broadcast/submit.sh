#!/usr/bin/env bash
# EX-287 Palm Economy (Cardano) - GUARDED broadcast wrapper.
# Requires CONFIRM_BROADCAST=YES_EX287, unfrozen guard credential, key from env only,
# and a prebuilt exploit tx body file. Currently refuses because admin freeze is live.
set -euo pipefail
cd "$(dirname "$0")"
if [[ "${CONFIRM_BROADCAST:-}" != "YES_EX287" ]]; then
  echo "Refusing to broadcast: set CONFIRM_BROADCAST=YES_EX287" >&2
  exit 2
fi
: "${KOIOS_API_URL:=https://api.koios.rest/api/v1}"
export KOIOS_API_URL
python3 palm_guard.py --broadcast
