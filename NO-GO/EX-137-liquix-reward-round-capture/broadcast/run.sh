#!/usr/bin/env bash
# EX-137 LiquiX exploit runner. Default: DRY-RUN simulation only (no key needed).
# Broadcast requires --broadcast, PRIVATE_KEY and CONFIRM_BROADCAST=YES.
set -euo pipefail
cd "$(dirname "$0")"
MODE="${1:---dry-run}"
RPC="${RPC_URL:-https://arb1.arbitrum.io/rpc}"

if [[ "$MODE" == "--broadcast" ]]; then
  : "${PRIVATE_KEY:?Set PRIVATE_KEY in env (never in files)}"
  if [[ "${CONFIRM_BROADCAST:-NO}" != "YES" ]]; then
    echo "REFUSING: set CONFIRM_BROADCAST=YES to broadcast (package is NO-GO: expected net ~\$1.90 < \$5 floor)." >&2
    exit 1
  fi
  forge script script/LiquiXExploit.s.sol:LiquiXExploit --rpc-url "$RPC" --broadcast --slow -vvvv
else
  CONFIRM_BROADCAST=NO forge script script/LiquiXExploit.s.sol:LiquiXExploit --rpc-url "$RPC" -vvvv
fi
