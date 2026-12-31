#!/usr/bin/env bash
# Broadcast submission is intentionally refused for EX-363 while the owner trigger is missing.
set -euo pipefail
cd "$(dirname "$0")"
[ "${CONFIRM_BROADCAST:-NO}" = "YES_I_UNDERSTAND_EX363_NO_GO" ] || { echo "ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX363_NO_GO"; exit 1; }
[ -n "${RPC_URL:-}" ] || { echo "ABORT: set RPC_URL (Base mainnet)"; exit 1; }
echo "REFUSED: EX-363 requires vault owner EOA 0x3161... resolveAndCollect (onlyOwner); not permissionless. NO-GO."
exit 2
