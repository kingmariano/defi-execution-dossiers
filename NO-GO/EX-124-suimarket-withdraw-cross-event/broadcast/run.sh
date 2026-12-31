#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
MODE="${1:-dry-run}"
: "${SUI_SENDER:?Set SUI_SENDER to the sender address (must own winning shares on the chosen EventMarket)}"
if [ "$MODE" = "broadcast" ]; then
  if [ "${CONFIRM_BROADCAST:-NO}" != "YES" ]; then
    echo "ABORT: broadcast requires CONFIRM_BROADCAST=YES and SUI_PRIVATE_KEY" >&2
    exit 1
  fi
  python3 submit.py --broadcast --sender "$SUI_SENDER" --preset "${2:-presidential}"
else
  echo "DRY-RUN (default): Sui GraphQL simulateTransaction only; no transaction signed or sent"
  python3 submit.py --dry-run --sender "$SUI_SENDER" --preset "${2:-presidential}"
fi
