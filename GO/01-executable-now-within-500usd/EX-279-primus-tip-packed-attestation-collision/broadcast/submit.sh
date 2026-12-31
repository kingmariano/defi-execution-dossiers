#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
: "${CONFIRM_BROADCAST:?set CONFIRM_BROADCAST=YES to permit broadcast}"
[ "$CONFIRM_BROADCAST" = "YES" ] || { echo "Refusing: CONFIRM_BROADCAST must be YES"; exit 1; }
: "${RPC_URL:?set RPC_URL}"
: "${PRIVATE_KEY:?set PRIVATE_KEY in env}"
: "${ATTESTATION_JSON:?set ATTESTATION_JSON}"
exec ./run.sh --broadcast
