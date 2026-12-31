#!/usr/bin/env bash
# EX-251 Moret rebalance drain (Polygon 137) — NO-GO audit package.
# Default: read-only dry-run (preflight + fresh fork proof). No key needed.
# Broadcast only via explicit env confirmation: see submit.sh / README.md.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MODE="${1:---dry-run}"
if [[ "$MODE" == "--broadcast" ]]; then
  exec bash "$HERE/submit.sh"
fi
echo "== EX-251 dry-run: read-only preflight (no key, no signing, no broadcast)"
PYTHONDONTWRITEBYTECODE=1 RPC_URL="${RPC_URL:-https://polygon-bor-rpc.publicnode.com}" python3 "$HERE/preflight.py"
echo "== EX-251 dry-run: fresh fork proof at pin 99926232 (constructor N=18, 10-call curve, negative controls)"
cd "$HERE"
forge test --match-contract MoretFreshTest -vv
echo "== dry-run complete. NO-GO: gross ceiling ~\$0.0478 USDC, max prepared net ~\$0.033 before bridge, expected net now after funding/repatriation \$0. Do not broadcast for profit."
