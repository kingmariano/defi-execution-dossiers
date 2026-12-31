#!/usr/bin/env bash
# EX-54 direct submission wrapper. Delegates to run.sh so all preflight/chain-id/codehash/
# state/confirm gates are identical. Cronos has no Flashbots; it uses a CometBFT FIFO
# mempool (app-side mempool optional in v1.8). Set BROADCAST_RPC_URL to your own node or a
# private/MEV-protected RPC (e.g. BlockPi MEV protection or 1inch Tx Gateway).
# Usage: ./submit.sh --dry-run | --broadcast-enter | --broadcast-exit
set -euo pipefail
cd "$(dirname "$0")"
exec ./run.sh "$@"
