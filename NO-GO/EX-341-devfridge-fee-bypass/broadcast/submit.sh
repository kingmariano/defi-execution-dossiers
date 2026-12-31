#!/usr/bin/env bash
# Guarded broadcast wrapper for EX-341 (NO-GO path; audit reproduction only).
set -euo pipefail
cd "$(dirname "$0")"
if [[ "${CONFIRM_BROADCAST:-NO}" != "YES" ]]; then
  echo "Refusing to broadcast: export CONFIRM_BROADCAST=YES after reading README.md." >&2
  exit 1
fi
if [[ "${ALLOW_UNPROFITABLE_BROADCAST:-NO}" != "YES" ]]; then
  echo "Refusing to broadcast NO-GO finding: set ALLOW_UNPROFITABLE_BROADCAST=YES only for audit reproduction." >&2
  exit 1
fi
: "${SOLANA_RPC_URL:=https://api.mainnet-beta.solana.com}"
export SOLANA_RPC_URL
echo "This finding is NO-GO (zero external profit; PASTA not tradable). Proceeding only because guards were explicitly set."
exec ./run.sh "$@"
