#!/usr/bin/env bash
# EX-121 Fill guarded launcher (Solana mainnet-beta). Default --dry-run: read-only preflight, no signing/broadcast.
# --broadcast requires CONFIRM_BROADCAST=YES_I_UNDERSTAND and SOLANA_SECRET_KEY/PAYER_KEYPAIR from env;
# this NO-GO package aborts broadcast when attacker-owned accrued launch fees are 0 (current state).
set -euo pipefail
cd "$(dirname "$0")"
MODE="--dry-run"
ARGS=()
while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run) MODE="--dry-run"; shift ;;
    --broadcast) MODE="--broadcast"; shift ;;
    --rpc-url) ARGS+=("--rpc-url" "${2:?missing rpc url}"); shift 2 ;;
    *) echo "Usage: $0 [--dry-run|--broadcast] [--rpc-url URL]" >&2; exit 2 ;;
  esac
done
if [[ "$MODE" == "--dry-run" ]]; then
  if [[ -n "${SOLANA_SECRET_KEY:-}" || -n "${PAYER_KEYPAIR:-}" ]]; then
    echo "ABORT: DRY_RUN=1: unset SOLANA_SECRET_KEY/PAYER_KEYPAIR before dry-run" >&2; exit 1
  fi
  exec python3 ./fill_guard.py --dry-run "${ARGS[@]}"
fi
: "${SOLANA_RPC_URL:?set SOLANA_RPC_URL for broadcast}"
: "${CONFIRM_BROADCAST:?set CONFIRM_BROADCAST=YES_I_UNDERSTAND for broadcast}"
exec python3 ./fill_guard.py --broadcast "${ARGS[@]}"
