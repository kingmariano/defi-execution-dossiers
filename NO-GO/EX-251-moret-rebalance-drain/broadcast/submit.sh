#!/usr/bin/env bash
# Guarded broadcast for EX-251. NO-GO economics: do not broadcast for profit.
# Requires all of:
#   PRIVATE_KEY (EOA key from env only; never printed)
#   RPC_URL (Polygon RPC; prefer private/validator RPC)
#   CONFIRM_BROADCAST=YES_BROADCAST_EX-251
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [[ "${CONFIRM_BROADCAST:-}" != "YES_BROADCAST_EX-251" ]]; then
  echo "ABORT: set CONFIRM_BROADCAST=YES_BROADCAST_EX-251 to broadcast (NO-GO: not recommended)." >&2
  exit 1
fi
if [[ -z "${PRIVATE_KEY:-}" ]]; then echo "ABORT: PRIVATE_KEY not set" >&2; exit 1; fi
if [[ -z "${RPC_URL:-}" ]]; then echo "ABORT: RPC_URL not set" >&2; exit 1; fi
echo "== preflight against RPC_URL (no key printed)"
PYTHONDONTWRITEBYTECODE=1 RPC_URL="$RPC_URL" python3 "$HERE/preflight.py"
cd "$HERE"
echo "== broadcasting single contract-creation tx (BatchDrain N=18) via forge script"
forge script script/Exploit.s.sol:Exploit --rpc-url "$RPC_URL" --broadcast -vv
