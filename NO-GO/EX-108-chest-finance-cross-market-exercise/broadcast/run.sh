#!/usr/bin/env bash
set -euo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# Default: READ-ONLY demo simulation (no key, no signature, no broadcast).
# For your own read-only simulation:
#   SOLANA_AUTHORITY=<pubkey> DESTINATION_TOKEN_ACC=<ata> CONTRACT_TOKEN_ACC=<ata> \
#   bash run.sh --dry-run --vault cash
export RPC_URL="${RPC_URL:-https://api.mainnet-beta.solana.com}"
if [[ "${1:-}" == "--dry-run" || "${1:-}" == "" ]]; then
  exec python3 "$DIR/exploit_chest.py" --demo-sim --dry-run "$@"
fi
exec python3 "$DIR/exploit_chest.py" --dry-run "$@"
