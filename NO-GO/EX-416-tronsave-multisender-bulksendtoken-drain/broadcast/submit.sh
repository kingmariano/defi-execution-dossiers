#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if [ -z "${CONFIRM_BROADCAST:-}" ]; then
  echo "Refusing: set CONFIRM_BROADCAST=I_UNDERSTAND_SEND_TRON_TX" >&2
  exit 1
fi
if [ -z "${ACK_NO_GO:-}" ]; then
  echo "Refusing: NO-GO dossier; set ACK_NO_GO=I_ACCEPT_SUB_5_DRAIN" >&2
  exit 1
fi
if [ -z "${TRON_PRIVATE_KEY:-}" ]; then
  echo "Refusing: set TRON_PRIVATE_KEY in env only (never in files/commands)" >&2
  exit 1
fi
exec python3 tronsave_drain.py --broadcast
