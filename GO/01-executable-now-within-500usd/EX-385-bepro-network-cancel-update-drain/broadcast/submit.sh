#!/usr/bin/env bash
set -euo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STEP="${1:-}"
if [[ -z "$STEP" ]]; then echo "usage: CONFIRM_BROADCAST=YES ACKNOWLEDGE_MAINNET_RISK=YES bash submit.sh <step0b|step1|step2|step3>"; exit 2; fi
[[ "${CONFIRM_BROADCAST:-NO}" == "YES" ]] || { echo "ABORT: CONFIRM_BROADCAST != YES"; exit 3; }
[[ "${ACKNOWLEDGE_MAINNET_RISK:-NO}" == "YES" ]] || { echo "ABORT: ACKNOWLEDGE_MAINNET_RISK != YES"; exit 3; }
[[ -n "${PRIVATE_KEY:-}" ]] || { echo "ABORT: PRIVATE_KEY missing from env"; exit 3; }
[[ -n "${ATTACKER_ADDRESS:-}" ]] || { echo "ABORT: ATTACKER_ADDRESS missing from env"; exit 3; }
exec bash "$DIR/run.sh" "$STEP" --broadcast
