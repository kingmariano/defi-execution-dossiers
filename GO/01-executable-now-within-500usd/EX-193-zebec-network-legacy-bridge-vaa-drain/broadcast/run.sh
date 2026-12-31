#!/usr/bin/env bash
# Default dry-run (never signs/broadcasts). Usage:
#   ./run.sh preflight
#   ./run.sh plan
#   ./run.sh bsc-tx --victim <sender_hex>
#   ./run.sh verify-post --victim <sender_hex> [--vaa-b64 <b64>]
#   ./run.sh drain --victim <sender_hex> [--vaa-b64 <b64>]
set -euo pipefail
cd "$(dirname "$0")"
exec python3 zebec_broadcast.py "$@"
