#!/usr/bin/env bash
# Submit a raw already-signed transaction (hex string or file path) for EX-146.
# This script does NOT sign, hold keys, or broadcast by itself unless you invoke it.
# Usage: RPC_URL="<metis rpc>" ./submit.sh <signed-raw-tx-hex-or-file>
set -euo pipefail
if [[ $# -ne 1 ]]; then echo "usage: $0 <signed-raw-tx-hex-or-file>" >&2; exit 2; fi
if [[ -z "${RPC_URL:-}" ]]; then echo "ABORT: set RPC_URL" >&2; exit 1; fi
RAW="$1"
if [[ -f "$RAW" ]]; then RAW="$(tr -d '[:space:]' < "$RAW")"; fi
[[ "$RAW" == 0x* ]] || RAW="0x$RAW"
cast publish --rpc-url "$RPC_URL" "$RAW"
