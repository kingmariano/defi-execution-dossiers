#!/usr/bin/env bash
# Guarded broadcast wrapper for EX-193. Requires explicit CONFIRM_BROADCAST=YES,
# BSC_PRIVATE_KEY / SOLANA_PRIVATE_KEY in env, and destination RPC env names.
# Never prints keys. Dry-run remains default in zebec_broadcast.py.
set -euo pipefail
if [[ "${CONFIRM_BROADCAST:-}" != "YES" ]]; then
  echo "ABORT: export CONFIRM_BROADCAST=YES to broadcast" >&2; exit 3
fi
if [[ -z "${BSC_PRIVATE_KEY:-}" || -z "${SOLANA_PRIVATE_KEY:-}" ]]; then
  echo "ABORT: BSC_PRIVATE_KEY and SOLANA_PRIVATE_KEY env are required" >&2; exit 3
fi
if [[ -z "${SOLANA_ATTACKER:-}" ]]; then
  echo "ABORT: SOLANA_ATTACKER (base58 pubkey) env is required" >&2; exit 3
fi
cd "$(dirname "$0")"
exec python3 zebec_broadcast.py "$@" --broadcast
