#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ "${CONFIRM_BROADCAST:-0}" != "1" ]]; then
  echo "Refusing to broadcast: explicit CONFIRM_BROADCAST=1 is required. Run ./run.sh for dry-run." >&2
  exit 1
fi
exec ./run.sh
