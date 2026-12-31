#!/usr/bin/env bash
# EX-58 Rujira Liquidations preference-DoS — guarded runner (THORChain thorchain-1, CosmWasm).
# DEFAULTS TO DRY-RUN. No key/secret is stored in files; use env vars only.
set -euo pipefail
cd "$(dirname "$0")"
export PYTHONDONTWRITEBYTECODE=1
export THOR_RPC_URL="${THOR_RPC_URL:-https://gateway.liquify.com/chain/thorchain_rpc}"
export THOR_API_URL="${THOR_API_URL:-https://gateway.liquify.com/chain/thorchain_api}"

MODE="${1:---dry-run}"
case "$MODE" in
  preflight|plan|--dry-run|simulate|--simulate)
    exec python3 ex58_preference.py "$MODE"
    ;;
  --broadcast|broadcast)
    if [[ "${CONFIRM_BROADCAST:-}" != "YES_I_UNDERSTAND" ]]; then
      echo "ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND to broadcast (EX-58 is NO-GO economics)" >&2
      exit 1
    fi
    if [[ -z "${THOR_MNEMONIC:-}" && -z "${THOR_PRIVATE_KEY:-}" ]]; then
      echo "ABORT: set THOR_MNEMONIC or THOR_PRIVATE_KEY for signing" >&2
      exit 1
    fi
    exec python3 ex58_preference.py broadcast
    ;;
  *)
    echo "usage: $0 [preflight|plan|--dry-run|simulate|--broadcast]" >&2
    exit 2
    ;;
esac
