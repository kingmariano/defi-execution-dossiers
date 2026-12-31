#!/usr/bin/env bash
# EX-118 broadcast-only wrapper. Requires explicit confirmation env and key from env.
set -euo pipefail
cd "$(dirname "$0")"
if [ "${CONFIRM_BROADCAST:-}" != "YES_BROADCAST_EX118" ]; then
  echo "ABORT: set CONFIRM_BROADCAST=YES_BROADCAST_EX118" >&2; exit 1
fi
if [ -z "${OSMOSIS_PRIVATE_KEY:-}" ] && [ -z "${OSMOSIS_MNEMONIC:-}" ]; then
  echo "ABORT: export OSMOSIS_PRIVATE_KEY or OSMOSIS_MNEMONIC locally (never in a file)" >&2; exit 1
fi
: "${OSMOSIS_LCD_URL:?ABORT: export OSMOSIS_LCD_URL (Osmosis LCD endpoint; prefer dedicated/trusted endpoint)}"
exec ./run.sh --broadcast
