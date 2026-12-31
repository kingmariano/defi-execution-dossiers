#!/usr/bin/env bash
# EX-132 direct submission wrapper. Delegates to run.sh --broadcast with all
# preflight, chain-id/codehash/state checks and confirm gates (including NO-GO override).
# Robinhood Chain (Arbitrum Nitro) has no public pending-tx mempool/private relay;
# submit via the sequencer RPC or a trusted private RPC as BROADCAST_RPC_URL.
set -euo pipefail
cd "$(dirname "$0")"
exec ./run.sh --broadcast
