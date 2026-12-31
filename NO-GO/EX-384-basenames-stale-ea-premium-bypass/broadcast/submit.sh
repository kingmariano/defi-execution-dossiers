#!/usr/bin/env bash
set -euo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
[[ "${CONFIRM_BROADCAST:-NO}" == "YES" ]] || { echo "ABORT: CONFIRM_BROADCAST != YES"; exit 3; }
[[ "${ACKNOWLEDGE_NO_GO:-NO}" == "YES" ]] || { echo "ABORT: NO-GO package; requires ACKNOWLEDGE_NO_GO=YES and a verified current-root proof"; exit 3; }
[[ -n "${PRIVATE_KEY:-}" ]] || { echo "ABORT: PRIVATE_KEY missing from env"; exit 3; }
[[ -n "${MERKLE_PROOF:-}" ]] || { echo "ABORT: MERKLE_PROOF missing from env"; exit 3; }
exec bash "$DIR/run.sh" --broadcast
