#!/usr/bin/env bash
# EX-287 Palm Economy (Cardano) - default DRY-RUN preflight; no signing/submission.
set -euo pipefail
cd "$(dirname "$0")"
: "${KOIOS_API_URL:=https://api.koios.rest/api/v1}"
export KOIOS_API_URL
echo "== EX-287 DRY-RUN preflight (read-only) =="
python3 palm_guard.py --dry-run
python3 palm_guard.py --write-intent >/dev/null
echo "wrote unsigned_tx_intent.json (exploit_enabled=$(python3 -c 'import json;print(json.load(open("unsigned_tx_intent.json"))["exploit_enabled"])'))"
echo "Broadcast is blocked while field8 guard credential is Script(00..00) (admin freeze e1fdaa...)."
