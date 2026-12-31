#!/usr/bin/env bash
# EX-356 Cabal stale-cache claim — guarded launcher for Initia L1 (interwoven-1).
# Default = --dry-run (read-only REST preflight; no signing/broadcast).
# Broadcast requires --broadcast AND CONFIRM_BROADCAST=YES, plus env keys (never files).
# NOTE: At verified pin 24693849 (2026-12-29T14:14:31Z) Initia L1 is halted and a sunset
# migration proposal is pending; dry-run exits 2 with blockers. Do not expect broadcast to work.
set -euo pipefail
cd "$(dirname "$0")"
MODE="dry-run"
[[ "${1:-}" == "--broadcast" ]] && { MODE="broadcast"; shift || true; }
[[ "${1:-}" == "--dry-run" ]] && shift || true
if [[ "$MODE" == "broadcast" ]]; then
  [[ "${CONFIRM_BROADCAST:-}" == "YES" ]] || { echo "ABORT: broadcast requires CONFIRM_BROADCAST=YES" >&2; exit 2; }
fi
export INITIA_REST_URL="${INITIA_REST_URL:-https://rest.initia.xyz}"
export INITIA_RPC_URL="${INITIA_RPC_URL:-https://rpc.initia.xyz}"
if [[ "$MODE" == "broadcast" ]]; then
  python3 ./initia_claim.py --broadcast "$@"
else
  python3 ./initia_claim.py --dry-run "$@"
fi
