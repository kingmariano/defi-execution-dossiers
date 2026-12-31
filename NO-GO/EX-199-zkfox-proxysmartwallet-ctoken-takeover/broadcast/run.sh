#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
MODE="${1:---dry-run}"
if [ "$MODE" = "--broadcast" ] || [ "$MODE" = "broadcast" ]; then
  exec bash ./submit.sh
fi
# Default: read-only preflight / trace simulation. No key required.
python3 ./preflight.py
echo "Unsigned transaction plan (see unsigned_tx.json):"
cat ./unsigned_tx.json
echo "DRY-RUN COMPLETE: no transaction signed or broadcast."
