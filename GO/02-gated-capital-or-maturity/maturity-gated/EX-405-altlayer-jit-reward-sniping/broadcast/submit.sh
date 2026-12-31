#!/usr/bin/env bash
# Guarded broadcast wrapper for EX-405 AltLayer package.
# Stage sequence: STAGE=enter -> (wait >=90 days or hold until endTime) -> STAGE=cooldown ->
# wait 21 days -> STAGE=exit. Every broadcast requires explicit confirmation.
set -euo pipefail
cd "$(dirname "$0")"
[ "${CONFIRM_BROADCAST:-}" = "YES" ] || { echo "ABORT: set CONFIRM_BROADCAST=YES to broadcast EX-405" >&2; exit 3; }
[ -n "${PRIVATE_KEY:-}" ] || { echo "ABORT: PRIVATE_KEY env missing" >&2; exit 3; }
[ -n "${PRIVATE_RPC_URL:-}" ] || { echo "ABORT: PRIVATE_RPC_URL env missing (Flashbots Protect REDACTED or MEV Blocker https://rpc.mevblocker.io)" >&2; exit 3; }
STAGE="${STAGE:?set STAGE=enter|harvest|cooldown|exit}" ./run.sh --broadcast
